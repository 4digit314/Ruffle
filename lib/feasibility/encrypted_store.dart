import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:sqlite3/sqlite3.dart';

/// Feasibility code for WP02. It is not the production repository/schema.
abstract interface class SecretStore {
  Future<String?> read();
  Future<void> write(String secret);
  Future<void> syncDirectory(String path);
}

class AndroidSecretStore implements SecretStore {
  static const _channel = MethodChannel('ruffle/wp02_keystore');

  @override
  Future<String?> read() => _channel.invokeMethod<String>('read');

  @override
  Future<void> write(String secret) =>
      _channel.invokeMethod<void>('write', secret);
  @override
  Future<void> syncDirectory(String path) =>
      _channel.invokeMethod<void>('syncDirectory', path);
}

class BootstrapFailure implements Exception {
  const BootstrapFailure(this.reason);
  final String reason;
  @override
  String toString() => 'BootstrapFailure: $reason';
}

class EncryptedStore {
  EncryptedStore(this.file, this.secrets);
  final File file;
  final SecretStore secrets;

  static final Map<String, Future<void>> _opening = {};

  Future<Database> open() async {
    final parent = await file.parent.resolveSymbolicLinks();
    final path =
        '$parent${Platform.pathSeparator}${file.uri.pathSegments.last}';
    final previous = _opening[path];
    final done = Completer<void>();
    _opening[path] = done.future;
    try {
      if (previous != null) await previous;
      return await _openLocked();
    } finally {
      done.complete();
      if (identical(_opening[path], done.future)) _opening.remove(path);
    }
  }

  Future<Database> _openLocked() async {
    final exists = await file.exists();
    final stage = File('${file.path}.wp02-stage');
    final stageExists = await stage.exists();
    final hasSidecar =
        await File('${file.path}-wal').exists() ||
        await File('${file.path}-journal').exists() ||
        await File('${file.path}-shm').exists();
    final stageHasSidecar =
        await File('${stage.path}-wal').exists() ||
        await File('${stage.path}-journal').exists() ||
        await File('${stage.path}-shm').exists();
    if ((!exists && hasSidecar) || (!stageExists && stageHasSidecar)) {
      throw const BootstrapFailure(
        'Orphaned database sidecar requires recovery',
      );
    }
    final String? saved;
    try {
      saved = await secrets.read();
    } catch (_) {
      throw const BootstrapFailure('Secure key unavailable');
    }
    if (saved == null &&
        (exists || hasSidecar || stageExists || stageHasSidecar)) {
      throw const BootstrapFailure('Database exists without its secure key');
    }
    var key = saved;
    if (key == null) {
      final random = Random.secure();
      key = List.generate(
        32,
        (_) => random.nextInt(256),
      ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
      try {
        await secrets.write(key);
        if (await secrets.read() != key) {
          throw const BootstrapFailure('Secure key did not persist');
        }
      } catch (_) {
        throw const BootstrapFailure('Unable to persist secure key');
      }
    }
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) {
      throw const BootstrapFailure('Invalid secure key');
    }
    Database? db;
    try {
      if (!exists) {
        // Only this reserved staging path may contain an unfinished bootstrap.
        // Unknown non-empty databases at the final path are never recreated.
        db = _openCipher(stage, key, OpenMode.readWriteCreate);
        final tables = db.select(
          "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
        );
        if (tables.isEmpty) {
          db.execute('PRAGMA synchronous = FULL');
          db.execute('BEGIN IMMEDIATE');
          db.execute(
            'CREATE TABLE wp02_metadata (id INTEGER PRIMARY KEY, profile TEXT NOT NULL)',
          );
          db.execute("INSERT INTO wp02_metadata VALUES (1, 'chacha20-v1')");
          db.execute('COMMIT');
        } else if (tables.length != 1 ||
            tables.single['name'] != 'wp02_metadata') {
          throw const BootstrapFailure('Unknown staging database');
        }
        _verifyMarker(db);
        db.close();
        db = null;
        if (await File('${stage.path}-wal').exists() ||
            await File('${stage.path}-journal').exists() ||
            await File('${stage.path}-shm').exists()) {
          throw const BootstrapFailure('Staging sidecar requires recovery');
        }
        if (await file.exists()) {
          throw const BootstrapFailure('Database appeared during bootstrap');
        }
        await stage.rename(file.path);
      }
      await secrets.syncDirectory(file.parent.absolute.path);
      db = _openCipher(file, key, OpenMode.readWrite);
      _verifyMarker(db);
      db.execute('PRAGMA foreign_keys = ON');
      db.execute('PRAGMA synchronous = FULL');
      db.execute('PRAGMA busy_timeout = 5000');
      db.execute('PRAGMA temp_store = MEMORY');
      db.select('PRAGMA journal_mode = WAL');
      return db;
    } catch (_) {
      db?.close();
      throw const BootstrapFailure('Encrypted database cannot be opened');
    }
  }

  /// Open the existing WP02 database for an isolated media reader only.
  static Database openMediaReader(File target, String key) {
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) {
      throw const BootstrapFailure('Invalid secure key');
    }
    final db = _openCipher(target, key, OpenMode.readOnly);
    try {
      _verifyMarker(db);
      db.execute('PRAGMA query_only = ON');
      db.execute('PRAGMA temp_store = MEMORY');
      return db;
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  /// Import worker connection; the caller must serialize writers for this spike.
  static Database openMediaWriter(File target, String key) {
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) {
      throw const BootstrapFailure('Invalid secure key');
    }
    final db = _openCipher(target, key, OpenMode.readWrite);
    try {
      _verifyMarker(db);
      db.execute('PRAGMA foreign_keys = ON');
      db.execute('PRAGMA synchronous = FULL');
      db.execute('PRAGMA busy_timeout = 5000');
      db.execute('PRAGMA temp_store = MEMORY');
      db.select('PRAGMA journal_mode = WAL');
      return db;
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  static Database _openCipher(File target, String key, OpenMode mode) {
    final db = sqlite3.open(target.path, mode: mode);
    try {
      db.execute("PRAGMA cipher = 'chacha20'");
      final cipher = db.select('PRAGMA cipher');
      if (cipher.length != 1 || cipher.first.values.first != 'chacha20') {
        throw const BootstrapFailure('Encrypted SQLite unavailable');
      }
      db.execute('PRAGMA legacy = 0');
      db.execute('PRAGMA hmac_check = 1');
      db.execute('PRAGMA key = "x\'$key\'"');
      db.select('SELECT count(*) FROM sqlite_master');
      return db;
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  static void _verifyMarker(Database db) {
    final marker = db.select('SELECT profile FROM wp02_metadata WHERE id = 1');
    if (marker.length != 1 || marker.first['profile'] != 'chacha20-v1') {
      throw const BootstrapFailure('Unknown database profile');
    }
  }
}
