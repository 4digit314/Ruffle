import 'package:flutter/services.dart';

import '../data/database/storage.dart';

/// Android production envelope; its alias and file are distinct from WP02.
final class AndroidDatabaseKeyStore
    implements DatabaseKeyStore, DatabaseOwnership {
  const AndroidDatabaseKeyStore();
  static const _channel = MethodChannel('ruffle/database_key');
  static const _ownership = MethodChannel('ruffle/database_owner');

  @override
  Future<String?> acquireOwnership(String path) =>
      _ownership.invokeMethod<String>('acquire', path);

  @override
  Future<void> releaseOwnership(String path, String token) =>
      _ownership.invokeMethod<void>('release', {'path': path, 'token': token});

  @override
  Future<String?> read() => _channel.invokeMethod<String>('read');
  @override
  Future<void> write(String key) => _channel.invokeMethod<void>('write', key);
  @override
  Future<void> syncDirectory(String path) =>
      _channel.invokeMethod<void>('syncDirectory', path);
}
