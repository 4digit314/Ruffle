import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show IsolateNameServer;

import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:sqlite3/sqlite3.dart';

import 'drift_connection.dart';
import 'schema.dart';

/// Supplied by the platform key service. It must persist keys before returning.
abstract interface class DatabaseKeyStore {
  Future<String?> read();
  Future<void> write(String key);
  Future<void> syncDirectory(String path);
}

/// Reports usable bytes on the filesystem that contains the database.
abstract interface class DatabaseSpaceProbe {
  Future<int> availableBytes(String directory);
}

final class PlatformDatabaseSpaceProbe implements DatabaseSpaceProbe {
  const PlatformDatabaseSpaceProbe();
  static const _channel = MethodChannel('ruffle/database_space');
  @override
  Future<int> availableBytes(String directory) async {
    final value = await _channel.invokeMethod<int>('availableBytes', directory);
    if (value == null || value < 0) throw StateError('Invalid available space');
    return value;
  }
}

// Leave enough headroom for a DB-sized journal and overhead. This is a
// conservative estimate, not a guarantee against concurrent space consumption.
int migrationSpaceReserve(int databaseBytes) =>
    max(256 * 1024 * 1024, 2 * databaseBytes + 64 * 1024 * 1024);

Future<void> _preflightMigration(
  DatabaseSpaceProbe probe,
  String directory,
  File file,
) async {
  try {
    final bytes = await probe.availableBytes(directory);
    if (bytes < 0) throw StateError('Invalid available space');
    var size = await file.exists() ? await file.length() : 0;
    for (final suffix in ['-wal', '-journal']) {
      final sidecar = File('${file.path}$suffix');
      if (await sidecar.exists()) size += await sidecar.length();
    }
    if (bytes < migrationSpaceReserve(size)) {
      throw const StoreException(StoreFailure.storageFull);
    }
  } on StoreException {
    rethrow;
  } catch (_) {
    throw const StoreException(StoreFailure.storageUnavailable);
  }
}

enum StoreFailure {
  keyUnavailable,
  databaseCorrupt,
  unsupportedFormat,
  busy,
  storageFull,
  storageUnavailable,
}

class StoreException implements Exception {
  const StoreException(this.failure);
  final StoreFailure failure;
}

/// The single in-process owner of an encrypted database. Writes are accepted in
/// order and committed atomically through Drift; transaction handles must not
/// be retained after their callback completes. Key custody and platform recovery belong to WP08.
final class EncryptedDatabase {
  EncryptedDatabase._(this._path, this._key, this._db, this._ownerPort);
  final String _path;
  final String _key;
  final RuffleDriftDatabase _db;
  final ReceivePort _ownerPort;
  static final Set<String> _owners = {};
  Future<void> _tail = Future.value();
  final Set<Future<void>> _reads = {};
  final Set<MediaReadHandle> _handles = {};
  bool _closing = false;
  final Completer<void> _closed = Completer<void>();

  static Future<EncryptedDatabase> open(
    File file,
    DatabaseKeyStore keys, {
    DatabaseSpaceProbe space = const PlatformDatabaseSpaceProbe(),
  }) async {
    final parent = await file.parent.resolveSymbolicLinks();
    final path =
        '$parent${Platform.pathSeparator}${file.uri.pathSegments.last}';
    if (!_owners.add(path)) throw const StoreException(StoreFailure.busy);
    final ownerPort = ReceivePort();
    if (!IsolateNameServer.registerPortWithName(
      ownerPort.sendPort,
      'ruffle.database.owner.$path',
    )) {
      ownerPort.close();
      _owners.remove(path);
      throw const StoreException(StoreFailure.busy);
    }
    Database? db;
    try {
      final target = File(path);
      final stage = File('$path.bootstrap');
      final exists = await target.exists();
      final staged = await stage.exists();
      for (final candidate in [target, stage]) {
        for (final suffix in ['-wal', '-shm', '-journal']) {
          if (!await candidate.exists() &&
              await File('${candidate.path}$suffix').exists()) {
            throw const StoreException(StoreFailure.databaseCorrupt);
          }
        }
      }
      if (exists && staged) {
        throw const StoreException(StoreFailure.databaseCorrupt);
      }
      String? key;
      try {
        key = await keys.read();
      } catch (_) {
        throw const StoreException(StoreFailure.keyUnavailable);
      }
      if (key == null && (exists || staged)) {
        throw const StoreException(StoreFailure.keyUnavailable);
      }
      if (key == null) {
        final random = Random.secure();
        key = List.generate(
          32,
          (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
        try {
          await keys.write(key);
          if (await keys.read() != key) throw StateError('key not persisted');
        } catch (_) {
          throw const StoreException(StoreFailure.keyUnavailable);
        }
      }
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) {
        throw const StoreException(StoreFailure.keyUnavailable);
      }

      if (!exists) {
        await _preflightMigration(space, parent, stage);
        db = _openCipher(stage.path, key, OpenMode.readWriteCreate);
        migrateDatabase(db);
        db.close();
        db = null;
        for (final suffix in ['-wal', '-shm', '-journal']) {
          if (await File('${stage.path}$suffix').exists()) {
            throw const StoreException(StoreFailure.databaseCorrupt);
          }
        }
        if (await target.exists()) {
          throw const StoreException(StoreFailure.busy);
        }
        await stage.rename(path);
      }

      await keys.syncDirectory(parent);
      db = _openCipher(path, key, OpenMode.readWrite);
      if (db.select('PRAGMA user_version').single.values.single == 0) {
        throw const StoreException(StoreFailure.unsupportedFormat);
      }

      final version =
          db.select('PRAGMA user_version').single.values.single as int;
      if (version < databaseSchemaVersion) {
        await _preflightMigration(space, parent, target);
      }
      migrateDatabase(db);
      if (db.select('PRAGMA quick_check').single.values.single != 'ok') {
        throw const StoreException(StoreFailure.databaseCorrupt);
      }
      db.execute('PRAGMA synchronous = FULL');
      db.execute('PRAGMA busy_timeout = 5000');
      db.execute('PRAGMA temp_store = MEMORY');
      db.select('PRAGMA journal_mode = WAL');

      // Close the verified bootstrap connection before opening the one writer
      // on a worker isolate. Never send an open native database across isolates.
      db.close();
      db = null;
      final workerPath = path;
      final workerKey = key;
      final worker = await DriftIsolate.spawn(
        () => NativeDatabase.opened(
          RuffleDriftDatabase.configureConnection(
            _openCipher(workerPath, workerKey, OpenMode.readWrite),
          ),
        ),
      );
      RuffleDriftDatabase? drift;
      try {
        final connection = await worker.connect(singleClientMode: true);
        drift = RuffleDriftDatabase.worker(connection.executor);
        await drift.customSelect('SELECT 1').get();
        return EncryptedDatabase._(path, key, drift, ownerPort);
      } catch (_) {
        if (drift != null) {
          await drift.close();
        } else {
          await worker.shutdownAll();
        }
        rethrow;
      }
    } on StoreException {
      db?.close();
      IsolateNameServer.removePortNameMapping('ruffle.database.owner.$path');
      ownerPort.close();
      _owners.remove(path);
      rethrow;
    } on StateError {
      db?.close();
      IsolateNameServer.removePortNameMapping('ruffle.database.owner.$path');
      ownerPort.close();
      _owners.remove(path);
      throw const StoreException(StoreFailure.unsupportedFormat);
    } catch (_) {
      db?.close();
      IsolateNameServer.removePortNameMapping('ruffle.database.owner.$path');
      ownerPort.close();
      _owners.remove(path);
      throw const StoreException(StoreFailure.databaseCorrupt);
    }
  }

  /// Serializes Drift transactions. The scoped transaction cannot be reused
  /// after the callback completes.
  Future<T> write<T>(Future<T> Function(DriftTransaction) action) {
    if (_closing) return Future.error(const StoreException(StoreFailure.busy));
    final result = Completer<T>();
    // Keep isolate response handling independent of the caller's scheduling
    // zone. The returned future still delivers success/errors to the caller.
    Zone.root.run(() {
      _tail = _tail.then((_) async {
        try {
          result.complete(await _db.atomic(action));
        } catch (error, stack) {
          result.completeError(error, stack);
        }
      });
    });
    return result.future;
  }

  Future<void> reserveMedia({
    required String id,
    required String kind,
    required String mime,
    required int bytes,
    required int createdAt,
  }) => write((db) async {
    if (bytes < 0) throw ArgumentError.value(bytes, 'bytes');
    final rows = await db.select(
      "SELECT (SELECT COALESCE(SUM(byte_length), 0) FROM media_assets WHERE state IN ('Importing','Ready')) + (SELECT COALESCE(SUM(length(bytes)), 0) FROM media_thumbnails) AS used",
    );
    final used = rows.single['used'] as int;
    if (bytes > mediaQuotaBytes - used) {
      throw const StoreException(StoreFailure.storageFull);
    }
    await db.execute(
      "INSERT INTO media_assets (id,kind,byte_length,mime,state,created_at) VALUES (?,?,?,?,'Importing',?)",
      [id, kind, bytes, mime, createdAt],
    );
  });

  /// Creates a short-lived opaque handle pinned to an immutable ready revision.
  Future<MediaReadHandle> openMediaReader(String assetId) async {
    final rows = await write(
      (tx) => tx.select(
        "SELECT revision,byte_length,mime FROM media_assets WHERE id=? AND state='Ready'",
        [assetId],
      ),
    );
    if (_closing) throw const StoreException(StoreFailure.busy);
    if (rows.length != 1) throw StateError('Media asset unavailable');
    final handle = MediaReadHandle._(
      this,
      assetId,
      rows.single['revision'] as int,
      rows.single['byte_length'] as int,
      rows.single['mime'] as String,
    );
    _handles.add(handle);
    return handle;
  }

  Future<Uint8List> _read(String assetId, int revision, int chunkIndex) {
    if (_closing || _reads.length >= 4) {
      return Future.error(const StoreException(StoreFailure.busy));
    }
    if (chunkIndex < 0) return Future.error(ArgumentError.value(chunkIndex));
    final request = _spawnRead(_path, _key, assetId, revision, chunkIndex);
    final done = request.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _reads.add(done);
    done.whenComplete(() => _reads.remove(done));
    return request;
  }

  Future<void> close() async {
    if (_closing) return _closed.future;
    _closing = true;
    for (final handle in _handles.toList()) {
      handle.close();
    }
    await _tail;
    await Future.wait(_reads.toList());
    try {
      await _db.close();
    } finally {
      IsolateNameServer.removePortNameMapping('ruffle.database.owner.$_path');
      _ownerPort.close();
      _owners.remove(_path);
      _closed.complete();
    }
  }
}

/// A seek/stop invalidates earlier requests; late results are never delivered.
final class MediaReadHandle {
  MediaReadHandle._(
    this._store,
    this._asset,
    this._revision,
    this.byteLength,
    this.mime,
  );
  final EncryptedDatabase _store;
  final String _asset;
  final int _revision;
  final int byteLength;
  final String mime;
  static const int chunkSize = 256 * 1024;
  int _generation = 0;
  bool _closed = false;

  int get generation => _generation;
  int invalidate() {
    if (_closed) throw StateError('Media handle closed');
    return ++_generation;
  }

  Future<Uint8List> readChunk(int index, {required int generation}) async {
    if (_closed || generation != _generation) {
      throw const MediaReadInvalidated();
    }
    try {
      final bytes = await _store._read(_asset, _revision, index);
      if (_closed || generation != _generation) {
        throw const MediaReadInvalidated();
      }
      return bytes;
    } catch (_) {
      if (_closed || generation != _generation) {
        throw const MediaReadInvalidated();
      }
      rethrow;
    }
  }

  /// Reads at most one chunk of output, spanning two stored chunks if needed.
  /// Callers must advance the generation when seeking or stopping playback.
  Future<Uint8List> readRange(
    int offset,
    int length, {
    required int generation,
  }) async {
    if (_closed || generation != _generation) {
      throw const MediaReadInvalidated();
    }
    if (offset < 0 || length < 0 || length > chunkSize) {
      throw RangeError('Invalid media byte range');
    }
    if (offset >= byteLength || length == 0) return Uint8List(0);
    final end = (offset + length).clamp(0, byteLength);
    final output = BytesBuilder(copy: false);
    for (
      var index = offset ~/ chunkSize;
      index <= (end - 1) ~/ chunkSize;
      index++
    ) {
      final bytes = await readChunk(index, generation: generation);
      final expectedLength = (byteLength - index * chunkSize).clamp(
        0,
        chunkSize,
      );
      if (bytes.length != expectedLength) {
        throw StateError('Invalid media chunk length');
      }
      final start = index == offset ~/ chunkSize ? offset % chunkSize : 0;
      final stop = index == (end - 1) ~/ chunkSize
          ? (end - 1) % chunkSize + 1
          : bytes.length;
      output.add(Uint8List.sublistView(bytes, start, stop));
    }
    if (_closed || generation != _generation) {
      throw const MediaReadInvalidated();
    }
    return output.takeBytes();
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _generation++;
    _store._handles.remove(this);
  }
}

final class MediaReadInvalidated implements Exception {
  const MediaReadInvalidated();
}

const mediaQuotaBytes = 1024 * 1024 * 1024;

Future<Uint8List> _spawnRead(
  String path,
  String key,
  String assetId,
  int revision,
  int index,
) => Isolate.run(() => _readChunk(path, key, assetId, revision, index));

Database _openCipher(String path, String key, OpenMode mode) {
  final db = sqlite3.open(path, mode: mode);
  try {
    db.execute("PRAGMA cipher = 'chacha20'");
    if (db.select('PRAGMA cipher').single.values.single != 'chacha20') {
      throw StateError('cipher unavailable');
    }
    db.execute('PRAGMA legacy = 0');
    db.execute('PRAGMA hmac_check = 1');
    db.execute('PRAGMA key = "x\'$key\'"');
    db.select('SELECT count(*) FROM sqlite_master');
    db.execute('PRAGMA foreign_keys = ON');
    db.execute('PRAGMA recursive_triggers = ON');
    db.execute('PRAGMA temp_store = MEMORY');
    db.execute('PRAGMA synchronous = FULL');
    db.execute('PRAGMA busy_timeout = 5000');
    return db;
  } catch (_) {
    db.close();
    rethrow;
  }
}

Uint8List _readChunk(
  String path,
  String key,
  String assetId,
  int revision,
  int chunkIndex,
) {
  final db = _openCipher(path, key, OpenMode.readOnly);
  try {
    db.execute('PRAGMA query_only = ON');
    db.execute('PRAGMA temp_store = MEMORY');
    final rows = db.select(
      "SELECT c.bytes FROM media_chunks c JOIN media_assets a ON a.id=c.asset_id WHERE a.id=? AND a.state='Ready' AND a.revision=? AND c.chunk_index=?",
      [assetId, revision, chunkIndex],
    );
    if (rows.length != 1) throw StateError('Media chunk unavailable');
    return Uint8List.fromList(rows.single['bytes'] as Uint8List);
  } finally {
    db.close();
  }
}
