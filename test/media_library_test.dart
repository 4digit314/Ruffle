import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/media/application/media_library.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_service_test.dart' as fixture;

/// Trusted decoder seam; native decoder/content checks have separate tests.
class Source implements MediaImportSource {
  Source(this.bytes, {this.size, this.afterRead, this.failure = false});
  final Uint8List bytes;
  final int? size;
  final void Function()? afterRead;
  final bool failure;
  int offset = 0;
  bool closed = false;
  @override
  Future<MediaDescription> inspect() async => MediaDescription(
    kind: 'video',
    mime: 'video/mp4',
    byteLength: size ?? bytes.length,
    width: 1280,
    height: 720,
    durationMs: 1000,
    thumbnail: Uint8List.fromList([1, 2, 3]),
  );
  @override
  Future<Uint8List?> next() async {
    if (failure) throw StateError('provider failed');
    if (offset == bytes.length) return null;
    final end = (offset + 170003).clamp(0, bytes.length);
    final result = Uint8List.sublistView(bytes, offset, end);
    offset = end;
    afterRead?.call();
    return result;
  }

  @override
  Future<MediaDescription> verifyStored(
    Future<Uint8List> Function(int, int) read,
  ) async {
    expect(await read(0, 13), bytes.sublist(0, 13));
    expect(await read(bytes.length - 7, 20), bytes.sublist(bytes.length - 7));
    return inspect();
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

class MaximumSource extends Source {
  MaximumSource() : super(Uint8List(0), size: maximumImportBytes);
  final chunk = Uint8List(256 * 1024)..fillRange(0, 256 * 1024, 0x5a);
  int sent = 0;
  @override
  Future<Uint8List?> next() async {
    if (sent == maximumImportBytes) return null;
    sent += chunk.length;
    return chunk;
  }

  @override
  Future<MediaDescription> verifyStored(
    Future<Uint8List> Function(int, int) read,
  ) async {
    expect(await read(maximumImportBytes - 16, 16), List.filled(16, 0x5a));
    return inspect();
  }
}

void main() {
  late Directory dir;
  late EncryptedDatabase db;
  late AdminSession admin;
  late MediaLibrary library;
  var available = 4 * 1024 * 1024 * 1024;
  final bytes = Uint8List.fromList(List.generate(600003, (i) => i % 251));
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ruffle-media-import-');
    db = await EncryptedDatabase.open(
      File('${dir.path}/data.db'),
      fixture.Keys(),
      space: fixture.Space(),
    );
    admin = AdminSession(fixture.Credential());
    await admin.authenticate();
    available = 4 * 1024 * 1024 * 1024;
    library = MediaLibrary(db, admin, availableBytes: () async => available);
  });
  tearDown(() async {
    admin.dispose();
    await db.close();
    await dir.delete(recursive: true);
  });
  test('maximum-size import streams 400 bounded chunks without a full-file source buffer', () async {
    final source = MaximumSource();
    final id = await library.import(source);
    final chunks = await db.write(
      (tx) => tx.select(
        'SELECT count(*) AS n,max(length(bytes)) AS largest,sum(length(bytes)) AS total FROM media_chunks WHERE asset_id=?',
        [id],
      ),
    );
    expect(chunks.single, {
      'n': 400,
      'largest': 262144,
      'total': maximumImportBytes,
    });
    expect((await library.list()).single.byteLength, maximumImportBytes);
    expect(source.closed, isTrue);
  });
  test('short provider reads become dense chunks; hash dedup retains one Ready asset', () async {
    final source = Source(bytes);
    final id = await library.import(source);
    expect(source.closed, isTrue);
    expect(await library.import(Source(bytes)), id);
    final assets = await library.list();
    expect(assets.single.byteLength, bytes.length);
    final handle = await db.openMediaReader(id);
    expect(
      await handle.readRange(262140, 32, generation: 0),
      bytes.sublist(262140, 262172),
    );
    handle.close();
    final chunks = await db.write(
      (tx) => tx.select(
        'SELECT length(bytes) AS n FROM media_chunks ORDER BY chunk_index',
      ),
    );
    expect(chunks.map((row) => row['n']), [262144, 262144, 75715]);
    expect((await library.usage()).importedBytes, bytes.length + 3);
  });
  test(
    'cancellation preserves previously Ready bytes and cleans only staging',
    () async {
      final ready = await library.import(Source(bytes));
      final token = MediaImportCancellation();
      final source = Source(bytes, afterRead: token.cancel);
      await expectLater(
        library.import(source, cancellation: token),
        throwsA(isA<MediaImportCancelled>()),
      );
      expect(source.closed, isTrue);
      expect((await library.list()).single.id, ready);
      expect(
        await db.write(
          (tx) => tx.select("SELECT id FROM media_assets WHERE state!='Ready'"),
        ),
        isEmpty,
      );
    },
  );
  test('a changed admin grant cannot publish an import', () async {
    final source = Source(bytes, afterRead: admin.lock);
    await expectLater(
      library.import(source),
      throwsA(isA<AdminAuthenticationRequired>()),
    );
    await admin.authenticate();
    expect(await library.list(), isEmpty);
    expect(
      await db.write((tx) => tx.select('SELECT * FROM media_chunks')),
      isEmpty,
    );
  });
  test(
    'short, long and failing providers do not publish partial assets',
    () async {
      for (final source in [
        Source(bytes, size: bytes.length + 1),
        Source(bytes, size: 1),
        Source(bytes, failure: true),
      ]) {
        await expectLater(library.import(source), throwsA(anything));
        expect(source.closed, isTrue);
      }
      expect(await library.list(), isEmpty);
      expect(
        await db.write((tx) => tx.select('SELECT * FROM media_assets')),
        isEmpty,
      );
    },
  );
  test('storage reserve and maximum size reject before reading', () async {
    available = 256 * 1024 * 1024 - 1;
    final source = Source(bytes);
    await expectLater(library.import(source), throwsA(isA<StoreException>()));
    expect(source.offset, 0);
    available = 4 * 1024 * 1024 * 1024;
    final excessive = Source(bytes, size: maximumImportBytes + 1);
    await expectLater(library.import(excessive), throwsFormatException);
    expect(excessive.offset, 0);
  });
  test(
    'quota includes staging and thumbnails; Ready media remains immutable',
    () async {
      final ready = await library.import(Source(bytes));
      await db.reserveMedia(
        id: 'other-staging',
        kind: 'video',
        mime: 'video/mp4',
        bytes: mediaQuotaBytes - bytes.length - 3,
        createdAt: 0,
      );
      await expectLater(
        library.import(Source(bytes)),
        throwsA(isA<StoreException>()),
      );
      await expectLater(
        db.write(
          (tx) => tx.execute('DELETE FROM media_assets WHERE id=?', [ready]),
        ),
        throwsA(anything),
      );
      await MediaLibrary.cleanInterrupted(db);
      expect((await library.list()).single.id, ready);
      expect((await library.usage()).importedBytes, bytes.length + 3);
    },
  );
  test('startup cleanup removes interrupted chunks/thumbnails without touching Ready data', () async {
    final ready = await library.import(Source(bytes));
    await db.reserveMedia(
      id: 'interrupted',
      kind: 'image',
      mime: 'image/png',
      bytes: 10,
      createdAt: 0,
    );
    await db.write((tx) async {
      await tx.execute("INSERT INTO media_chunks VALUES('interrupted',0,?)", [
        Uint8List(10),
      ]);
      await tx.execute(
        "INSERT INTO media_thumbnails VALUES('interrupted','preview',?)",
        [Uint8List(3)],
      );
    });
    await MediaLibrary.cleanInterrupted(db);
    expect((await library.list()).single.id, ready);
    expect(
      await db.write(
        (tx) => tx.select("SELECT id FROM media_assets WHERE id='interrupted'"),
      ),
      isEmpty,
    );
  });
}
