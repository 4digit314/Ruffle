import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

/// WP03 feasibility storage. Only use with an already-keyed encrypted DB.
class MediaChunks {
  MediaChunks.reader(this.db);
  MediaChunks(this.db) {
    db.execute(
      'CREATE TABLE IF NOT EXISTS wp03_assets (id TEXT PRIMARY KEY, length INTEGER NOT NULL, digest TEXT NOT NULL, ready INTEGER NOT NULL)',
    );
    db.execute(
      'CREATE TABLE IF NOT EXISTS wp03_chunks (asset TEXT NOT NULL REFERENCES wp03_assets(id) ON DELETE CASCADE, number INTEGER NOT NULL, data BLOB NOT NULL, PRIMARY KEY(asset, number))',
    );
  }

  static const int chunkSize = 256 * 1024;
  static const int maxAssetBytes = 1024 * 1024 * 1024;
  final Database db;

  /// Call only with the import writer exclusively held.
  void cleanInterruptedImports() {
    db.execute(
      'DELETE FROM wp03_chunks WHERE asset IN (SELECT id FROM wp03_assets WHERE ready = 0)',
    );
    db.execute('DELETE FROM wp03_assets WHERE ready = 0');
  }

  /// Each import owns a new id; a failed or cancelled import removes only it.
  Future<void> importMedia(
    String id,
    Stream<List<int>> source, {
    bool Function()? cancelled,
    Future<bool> Function()? mayPublish,
  }) async {
    if (id.isEmpty) throw ArgumentError.value(id, 'id');
    db.execute('INSERT INTO wp03_assets VALUES (?, 0, ?, 0)', [id, '']);
    final digestSink = _DigestSink();
    final hash = sha256.startChunkedConversion(digestSink);
    var length = 0;
    var number = 0;
    var pending = BytesBuilder(copy: false);
    void flush() {
      final bytes = pending.takeBytes();
      if (bytes.isEmpty) return;
      db.execute('INSERT INTO wp03_chunks VALUES (?, ?, ?)', [
        id,
        number++,
        bytes,
      ]);
    }

    try {
      await for (final data in source) {
        if (data.length > chunkSize || length + data.length > maxAssetBytes) {
          throw const FormatException('Media exceeds import bounds');
        }
        var offset = 0;
        while (offset < data.length) {
          if (cancelled?.call() ?? false) throw const ImportCancelled();
          final count = (chunkSize - pending.length).clamp(
            0,
            data.length - offset,
          );
          final part = data.sublist(offset, offset + count);
          pending.add(part);
          hash.add(part);
          length += count;
          offset += count;
          if (pending.length == chunkSize) flush();
        }
      }
      if (cancelled?.call() ?? false) throw const ImportCancelled();
      flush();
      hash.close();
      if (length == 0) throw const FormatException('Empty media');
      final rows = db.select(
        'SELECT number, length(data) AS size FROM wp03_chunks WHERE asset = ? ORDER BY number',
        [id],
      );
      var total = 0;
      for (var i = 0; i < rows.length; i++) {
        final size = rows[i]['size'] as int;
        if (rows[i]['number'] != i ||
            size < 1 ||
            size > chunkSize ||
            (i < rows.length - 1 && size != chunkSize)) {
          throw StateError('Invalid media chunks');
        }
        total += size;
      }
      if (total != length) throw StateError('Invalid media length');
      final storedDigest = _DigestSink();
      final verifier = sha256.startChunkedConversion(storedDigest);
      for (var i = 0; i < rows.length; i++) {
        final chunk = db.select(
          'SELECT data FROM wp03_chunks WHERE asset = ? AND number = ?',
          [id, i],
        );
        verifier.add(chunk.single['data'] as Uint8List);
      }
      verifier.close();
      if (storedDigest.value.toString() != digestSink.value.toString()) {
        throw StateError('Media digest mismatch');
      }
      if ((cancelled?.call() ?? false) ||
          (mayPublish != null && !await mayPublish())) {
        throw const ImportCancelled();
      }
      db.execute(
        'UPDATE wp03_assets SET length = ?, digest = ?, ready = 1 WHERE id = ?',
        [length, digestSink.value.toString(), id],
      );
    } catch (_) {
      db.execute('DELETE FROM wp03_chunks WHERE asset = ?', [id]);
      db.execute('DELETE FROM wp03_assets WHERE id = ? AND ready = 0', [id]);
      rethrow;
    }
  }

  int length(String id) {
    final rows = db.select(
      'SELECT length FROM wp03_assets WHERE id = ? AND ready = 1',
      [id],
    );
    if (rows.length != 1) throw StateError('Media is unavailable');
    return rows.single['length'] as int;
  }

  Uint8List read(String id, int offset, int requested) {
    if (offset < 0 || requested < 0 || requested > chunkSize) {
      throw RangeError('Invalid media byte range');
    }
    final size = length(id);
    if (offset >= size || requested == 0) return Uint8List(0);
    final end = (offset + requested).clamp(0, size);
    final result = BytesBuilder(copy: false);
    for (var n = offset ~/ chunkSize; n <= (end - 1) ~/ chunkSize; n++) {
      final rows = db.select(
        'SELECT data FROM wp03_chunks WHERE asset = ? AND number = ?',
        [id, n],
      );
      if (rows.length != 1) throw StateError('Missing media chunk');
      final bytes = rows.single['data'] as Uint8List;
      final start = n == offset ~/ chunkSize ? offset % chunkSize : 0;
      final stop = n == (end - 1) ~/ chunkSize
          ? (end - 1) % chunkSize + 1
          : chunkSize;
      if (stop > bytes.length) throw StateError('Truncated media chunk');
      result.add(bytes.sublist(start, stop));
    }
    return result.takeBytes();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class ImportCancelled implements Exception {
  const ImportCancelled();
}
