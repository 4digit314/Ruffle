import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/security/android_key_store.dart';

class _Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String directory) async => 4 * 1024 * 1024 * 1024;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'platform key failure preserves encrypted database and never replaces key',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'wp08-key-error-',
      );
      final file = File('${directory.path}${Platform.pathSeparator}fixture.db');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('ruffle/database_key');
      const ownerChannel = MethodChannel('ruffle/database_owner');
      messenger.setMockMethodCallHandler(ownerChannel, (call) async {
        return call.method == 'acquire' ? 'test-lease' : null;
      });
      const keys = AndroidDatabaseKeyStore();
      String? savedKey;
      var invalidated = false;
      var writes = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'read':
            if (invalidated) throw PlatformException(code: 'KEY_UNAVAILABLE');
            return savedKey;
          case 'write':
            writes++;
            savedKey = call.arguments as String;
            return null;
          case 'syncDirectory':
            return null;
          default:
            throw MissingPluginException();
        }
      });
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        messenger.setMockMethodCallHandler(ownerChannel, null);
        await directory.delete(recursive: true);
      });
      var database = await EncryptedDatabase.open(file, keys, space: _Space());
      await database.write(
        (tx) => tx.execute(
          "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('synthetic','admin',1,'{}')",
        ),
      );
      await database.close();
      final original = await file.readAsBytes();
      expect(writes, 1);
      invalidated = true;
      await expectLater(
        EncryptedDatabase.open(file, keys, space: _Space()),
        throwsA(
          isA<StoreException>().having(
            (e) => e.failure,
            'failure',
            StoreFailure.keyUnavailable,
          ),
        ),
      );
      expect(
        writes,
        1,
        reason: 'a failed key read must never create a replacement key',
      );
      expect(await file.readAsBytes(), original);
      invalidated = false;
      database = await EncryptedDatabase.open(file, keys, space: _Space());
      final rows = await database.write(
        (tx) => tx.select('SELECT action FROM audit_entries'),
      );
      expect(rows.single['action'], 'synthetic');
      await database.close();
    },
  );
}
