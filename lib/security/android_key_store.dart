import 'package:flutter/services.dart';

import '../data/database/storage.dart';

/// Android production envelope; its alias and file are distinct from WP02.
final class AndroidDatabaseKeyStore implements DatabaseKeyStore {
  const AndroidDatabaseKeyStore();
  static const _channel = MethodChannel('ruffle/database_key');

  @override
  Future<String?> read() => _channel.invokeMethod<String>('read');
  @override
  Future<void> write(String key) => _channel.invokeMethod<void>('write', key);
  @override
  Future<void> syncDirectory(String path) =>
      _channel.invokeMethod<void>('syncDirectory', path);
}
