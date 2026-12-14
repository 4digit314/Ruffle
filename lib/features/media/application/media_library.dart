import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../../data/database/storage.dart';
import '../../../security/admin_mutation_executor.dart';
import '../../../security/admin_session.dart';
import '../../raffle/application/request_id.dart';

const maximumImportBytes = 100 * 1024 * 1024;

/// Sources must validate content using a decoder, without plaintext staging.
abstract interface class MediaImportSource {
  Future<MediaDescription> inspect();
  Future<Uint8List?> next();
  Future<MediaDescription> verifyStored(
    Future<Uint8List> Function(int offset, int length) read,
  );
  Future<void> close();
}

final class MediaDescription {
  const MediaDescription({
    required this.kind,
    required this.mime,
    required this.byteLength,
    required this.width,
    required this.height,
    required this.durationMs,
    required this.thumbnail,
  });
  final String kind, mime;
  final int byteLength, width, height, durationMs;
  final Uint8List thumbnail;
  void validate() {
    final still = kind == 'image' && {'image/jpeg', 'image/png'}.contains(mime);
    final gif = kind == 'animation' && mime == 'image/gif';
    final video = kind == 'video' && mime == 'video/mp4';
    final limit = still
        ? 4096
        : gif
        ? 1024
        : 1920;
    if ((!still && !gif && !video) ||
        byteLength < 1 ||
        byteLength > maximumImportBytes ||
        width < 1 ||
        height < 1 ||
        width > limit ||
        height > limit ||
        (video && width > 1080 && height > 1080) ||
        durationMs < 0 ||
        (still && durationMs != 0) ||
        (gif && (durationMs < 1 || durationMs > 15000)) ||
        (video && (durationMs < 1 || durationMs > 60000)) ||
        thumbnail.isEmpty ||
        thumbnail.length > 256 * 1024) {
      throw const FormatException('Unsupported media or media limits exceeded');
    }
  }
}

final class MediaImportCancellation {
  bool _cancelled = false;
  void Function()? _onCancel;
  void cancel() {
    _cancelled = true;
    _onCancel?.call();
  }

  void check() {
    if (_cancelled) throw const MediaImportCancelled();
  }
}

final class MediaImportCancelled implements Exception {
  const MediaImportCancelled();
}

final class LibraryAsset {
  const LibraryAsset({
    required this.id,
    required this.kind,
    required this.mime,
    required this.byteLength,
    required this.width,
    required this.height,
    required this.durationMs,
  });
  final String id, kind, mime;
  final int byteLength, width, height, durationMs;
}

/// Short authenticated transactions share the sole writer with draw commands.
/// Ready assets are retained; only unreferenced import staging can be cleaned.
final class MediaLibrary {
  MediaLibrary(this._db, this._session, {required this.availableBytes});
  final EncryptedDatabase _db;
  final AdminSession _session;
  final Future<int> Function() availableBytes;
  MediaImportCancellation? _active;
  void cancelActive() => _active?.cancel();

  static Future<void> cleanInterrupted(EncryptedDatabase db) => db.write((
    tx,
  ) async {
    for (final table in ['media_thumbnails', 'media_chunks']) {
      await tx.execute(
        "DELETE FROM $table WHERE asset_id IN (SELECT id FROM media_assets WHERE state IN ('Importing','Failed') AND NOT EXISTS (SELECT 1 FROM media_assignments m WHERE m.asset_id=media_assets.id))",
      );
    }
    await tx.execute(
      "DELETE FROM media_assets WHERE state IN ('Importing','Failed') AND NOT EXISTS (SELECT 1 FROM media_assignments m WHERE m.asset_id=media_assets.id)",
    );
  });

  Future<List<LibraryAsset>> list({int offset = 0}) {
    if (offset < 0) throw ArgumentError.value(offset);
    return AdminMutationExecutor(_db, _session).execute(
      (tx) async => [
        for (final row in await tx.select(
          "SELECT id,kind,mime,byte_length,width,height,duration_ms FROM media_assets WHERE state='Ready' ORDER BY created_at DESC,id LIMIT 50 OFFSET ?",
          [offset],
        ))
          LibraryAsset(
            id: row['id'] as String,
            kind: row['kind'] as String,
            mime: row['mime'] as String,
            byteLength: row['byte_length'] as int,
            width: row['width'] as int? ?? 0,
            height: row['height'] as int? ?? 0,
            durationMs: row['duration_ms'] as int? ?? 0,
          ),
      ],
    );
  }

  Future<({int importedBytes, int databaseBytes})> usage() =>
      AdminMutationExecutor(_db, _session).execute((tx) async {
        final bytes = await tx.select(
          "SELECT (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready')) + (SELECT COALESCE(SUM(length(bytes)),0) FROM media_thumbnails) AS n",
        );
        final pages = await tx.select('PRAGMA page_count');
        final size = await tx.select('PRAGMA page_size');
        return (
          importedBytes: bytes.single['n'] as int,
          databaseBytes:
              (pages.single.values.single as int) *
              (size.single.values.single as int),
        );
      });

  Future<String> import(
    MediaImportSource source, {
    MediaImportCancellation? cancellation,
    void Function(int received, int total)? progress,
  }) async {
    final token = cancellation ?? MediaImportCancellation();
    if (_active != null) {
      await source.close();
      throw StateError('Another import is in progress');
    }
    _active = token;
    token._onCancel = () {
      unawaited(source.close().catchError((Object _) {}));
    };
    String? staging;
    try {
      final grant = _session.captureGrant();
      final admin = AdminMutationExecutor(_db, _session);
      void check() {
        token.check();
        _session.requireGrant(grant);
      }

      check();
      final metadata = await source.inspect().timeout(
        const Duration(seconds: 30),
      );
      check();
      metadata.validate();
      final reserve = (metadata.byteLength * 2 + 64 * 1024 * 1024).clamp(
        256 * 1024 * 1024,
        1 << 62,
      );
      if (await availableBytes() < reserve) {
        throw const StoreException(StoreFailure.storageFull);
      }
      check();
      final id = newRequestId();
      await admin.execute((tx) async {
        check();
        final used = await tx.select(
          "SELECT (SELECT COALESCE(SUM(byte_length),0) FROM media_assets WHERE state IN ('Importing','Ready')) + (SELECT COALESCE(SUM(length(bytes)),0) FROM media_thumbnails) AS n",
        );
        if (metadata.byteLength + metadata.thumbnail.length >
            mediaQuotaBytes - (used.single['n'] as int)) {
          throw const StoreException(StoreFailure.storageFull);
        }
        await tx.execute(
          "INSERT INTO media_assets(id,kind,byte_length,mime,width,height,duration_ms,state,created_at) VALUES(?,?,?,?,?,?,?,'Importing',?)",
          [
            id,
            metadata.kind,
            metadata.byteLength,
            metadata.mime,
            metadata.width,
            metadata.height,
            metadata.durationMs,
            DateTime.now().toUtc().millisecondsSinceEpoch,
          ],
        );
        await tx.execute("INSERT INTO media_thumbnails VALUES(?,'preview',?)", [
          id,
          metadata.thumbnail,
        ]);
      });
      staging = id;
      final digest = _DigestSink();
      final hash = sha256.startChunkedConversion(digest);
      var buffer = Uint8List(MediaReadHandle.chunkSize);
      var filled = 0, received = 0, index = 0;
      while (true) {
        check();
        Uint8List? bytes;
        try {
          bytes = await source.next().timeout(const Duration(seconds: 30));
        } catch (_) {
          check();
          rethrow;
        }
        check();
        if (bytes == null) break;
        if (bytes.isEmpty ||
            bytes.length > MediaReadHandle.chunkSize ||
            bytes.length > metadata.byteLength - received) {
          throw const FormatException('Invalid or oversized media stream');
        }
        hash.add(bytes);
        received += bytes.length;
        var cursor = 0;
        while (cursor < bytes.length) {
          final count = (bytes.length - cursor).clamp(
            0,
            buffer.length - filled,
          );
          buffer.setRange(filled, filled + count, bytes, cursor);
          filled += count;
          cursor += count;
          if (filled == buffer.length) {
            await admin.execute((tx) async {
              check();
              await tx.execute('INSERT INTO media_chunks VALUES(?,?,?)', [
                id,
                index,
                buffer,
              ]);
            });
            index++;
            buffer = Uint8List(MediaReadHandle.chunkSize);
            filled = 0;
          }
        }
        progress?.call(received, metadata.byteLength);
        await Future<void>.delayed(Duration.zero);
      }
      if (received != metadata.byteLength) {
        throw const FormatException('Incomplete media stream');
      }
      if (filled > 0) {
        await admin.execute((tx) async {
          check();
          await tx.execute('INSERT INTO media_chunks VALUES(?,?,?)', [
            id,
            index,
            Uint8List.sublistView(buffer, 0, filled),
          ]);
        });
        index++;
      }
      hash.close();
      final verified = await source
          .verifyStored((offset, length) async {
            check();
            if (offset < 0 ||
                length < 0 ||
                length > MediaReadHandle.chunkSize) {
              throw RangeError('Invalid staged media range');
            }
            if (offset >= received || length == 0) return Uint8List(0);
            final end = (offset + length).clamp(0, received);
            final result = await admin.execute((tx) async {
              check();
              final rows = await tx.select(
                "SELECT c.chunk_index,c.bytes FROM media_chunks c JOIN media_assets a ON a.id=c.asset_id WHERE a.id=? AND a.state='Importing' AND c.chunk_index BETWEEN ? AND ? ORDER BY c.chunk_index",
                [
                  id,
                  offset ~/ MediaReadHandle.chunkSize,
                  (end - 1) ~/ MediaReadHandle.chunkSize,
                ],
              );
              final bytes = BytesBuilder(copy: false);
              for (final row in rows) {
                final chunk = row['chunk_index'] as int;
                final data = row['bytes'] as Uint8List;
                final start = (offset - chunk * MediaReadHandle.chunkSize)
                    .clamp(0, data.length);
                final stop = (end - chunk * MediaReadHandle.chunkSize).clamp(
                  0,
                  data.length,
                );
                bytes.add(Uint8List.sublistView(data, start, stop));
              }
              final output = bytes.takeBytes();
              if (output.length != end - offset) {
                throw const FormatException('Missing staged media bytes');
              }
              return output;
            });
            check();
            return result;
          })
          .timeout(const Duration(seconds: 60));
      check();
      verified.validate();
      if (verified.kind != metadata.kind ||
          verified.mime != metadata.mime ||
          verified.byteLength != received ||
          verified.width != metadata.width ||
          verified.height != metadata.height ||
          verified.durationMs != metadata.durationMs) {
        throw const FormatException('Media changed during import');
      }
      final result = await admin.execute((tx) async {
        check();
        final chunks = await tx.select(
          'SELECT count(*) AS n,COALESCE(sum(length(bytes)),0) AS bytes,min(chunk_index) AS lo,max(chunk_index) AS hi FROM media_chunks WHERE asset_id=?',
          [id],
        );
        if (chunks.single['n'] != index ||
            chunks.single['bytes'] != received ||
            chunks.single['lo'] != 0 ||
            chunks.single['hi'] != index - 1) {
          throw const FormatException('Incomplete media chunks');
        }
        final existing = await tx.select(
          "SELECT id FROM media_assets WHERE state='Ready' AND hash=? AND byte_length=? AND kind=? AND mime=? AND width=? AND height=? AND duration_ms=? LIMIT 1",
          [
            digest.value.toString(),
            received,
            metadata.kind,
            metadata.mime,
            metadata.width,
            metadata.height,
            metadata.durationMs,
          ],
        );
        if (existing.isNotEmpty) {
          await tx.execute('DELETE FROM media_thumbnails WHERE asset_id=?', [
            id,
          ]);
          await tx.execute('DELETE FROM media_chunks WHERE asset_id=?', [id]);
          await tx.execute('DELETE FROM media_assets WHERE id=?', [id]);
          return existing.single['id'] as String;
        }
        await tx.execute(
          "UPDATE media_thumbnails SET bytes=? WHERE asset_id=? AND variant='preview'",
          [verified.thumbnail, id],
        );
        await tx.execute(
          "UPDATE media_assets SET hash=?,state='Ready' WHERE id=? AND state='Importing'",
          [digest.value.toString(), id],
        );
        await tx.execute(
          "INSERT INTO audit_entries(event_id,action,actor_mode,utc_ms,payload_json) VALUES(NULL,'media_import','admin',?,'{}')",
          [DateTime.now().toUtc().millisecondsSinceEpoch],
        );
        return id;
      });
      staging = null;
      return result;
    } finally {
      try {
        await source
            .close()
            .timeout(const Duration(seconds: 5))
            .catchError((Object _) {});
      } finally {
        if (staging != null) {
          try {
            await _db.write((tx) async {
              for (final table in ['media_thumbnails', 'media_chunks']) {
                await tx.execute(
                  "DELETE FROM $table WHERE asset_id=? AND EXISTS (SELECT 1 FROM media_assets WHERE id=? AND state='Importing')",
                  [staging, staging],
                );
              }
              await tx.execute(
                "DELETE FROM media_assets WHERE id=? AND state='Importing'",
                [staging],
              );
            });
          } catch (_) {
            /* Interrupted staging is cleaned on the next open. */
          }
        }
        _active = null;
        token._onCancel = null;
      }
    }
  }
}

final class _DigestSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}
