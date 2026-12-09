import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/feasibility/media_chunks.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Database db;
  late MediaChunks chunks;
  setUp(() {
    db = sqlite3.openInMemory();
    db.execute('PRAGMA foreign_keys = ON');
    chunks = MediaChunks(db);
  });
  tearDown(() => db.close());

  test('imports and reads across chunk boundaries and EOF', () async {
    final input = Uint8List.fromList(
      List.generate(MediaChunks.chunkSize + 137, (i) => i % 251),
    );
    await chunks.importMedia(
      'fixture',
      Stream.fromIterable([
        input.sublist(0, 17),
        input.sublist(17, MediaChunks.chunkSize),
        input.sublist(MediaChunks.chunkSize),
      ]),
    );
    expect(chunks.length('fixture'), input.length);
    expect(
      chunks.read('fixture', MediaChunks.chunkSize - 20, 100),
      input.sublist(MediaChunks.chunkSize - 20, MediaChunks.chunkSize + 80),
    );
    expect(
      chunks.read('fixture', input.length - 5, 100),
      input.sublist(input.length - 5),
    );
    expect(chunks.read('fixture', input.length, 10), isEmpty);
    expect(() => chunks.read('fixture', -1, 1), throwsRangeError);
    expect(
      () => chunks.read('fixture', 0, MediaChunks.chunkSize + 1),
      throwsRangeError,
    );
  });

  test(
    'cancellation and source errors clean staging without touching ready data',
    () async {
      await chunks.importMedia('ready', Stream.value([1, 2, 3]));
      await expectLater(
        chunks.importMedia(
          'cancelled',
          Stream.value([4]),
          cancelled: () => true,
        ),
        throwsA(isA<ImportCancelled>()),
      );
      await expectLater(
        chunks.importMedia(
          'failed',
          Stream<List<int>>.error(StateError('source')),
        ),
        throwsStateError,
      );
      expect(
        db
            .select("SELECT id FROM wp03_assets ORDER BY id")
            .map((row) => row['id']),
        ['ready'],
      );
      expect(chunks.read('ready', 0, 3), [1, 2, 3]);
    },
  );

  test('missing and truncated chunks fail closed', () async {
    await chunks.importMedia(
      'fixture',
      Stream.fromIterable([
        List.filled(MediaChunks.chunkSize, 7),
        List.filled(5, 7),
      ]),
    );
    db.execute(
      "DELETE FROM wp03_chunks WHERE asset = 'fixture' AND number = 1",
    );
    expect(
      () => chunks.read('fixture', MediaChunks.chunkSize - 1, 2),
      throwsStateError,
    );
  });

  test(
    'cancellation after EOF prevents publication and preserves ready assets',
    () async {
      await chunks.importMedia('ready', Stream.value([1, 2, 3]));
      await expectLater(
        chunks.importMedia(
          'cancelled',
          Stream.value([4, 5]),
          mayPublish: () async => false,
        ),
        throwsA(isA<ImportCancelled>()),
      );
      expect(db.select('SELECT id FROM wp03_assets').single['id'], 'ready');
      expect(chunks.read('ready', 0, 3), [1, 2, 3]);
    },
  );
}
