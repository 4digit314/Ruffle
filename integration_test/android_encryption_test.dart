import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/feasibility/encrypted_store.dart';

class TestSecrets implements SecretStore {
  TestSecrets(this.value);
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String secret) async => value = secret;
  @override
  Future<void> syncDirectory(String path) async {}
}

class DriftProbeUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 1;
  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android Keystore and encrypted pages survive reopen', (
    tester,
  ) async {
    const testControl = MethodChannel('ruffle/wp02_test_control');
    expect(
      await testControl.invokeMethod<String>('packageName'),
      'com.example.ruffle.wp02test',
    );
    final storage = AndroidSecretStore();
    final root = await getApplicationSupportDirectory();
    final dir = await Directory('${root.path}/wp02-synthetic-test')
        .create(recursive: true);
    final file = File('${dir.path}/test.db');
    final store = EncryptedStore(file, storage);
    if (await file.exists()) {
      fail('An existing WP02 fixture must be reviewed before running again');
    }
    try {
      // The isolated fixture has no event or guest information.
      final db = await store.open();
      final key = await storage.read();
      expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(db.select('PRAGMA temp_store').single.values.single, 2);
      db.execute('CREATE TABLE sample (value TEXT NOT NULL)');
      db.execute(
        "INSERT INTO sample VALUES ('wp02-android-synthetic-sentinel')",
      );
      final watched = await testControl.invokeMethod<int>('startFileWatch');
      expect(watched, greaterThan(0));
      final control = File('${dir.path}/wp02-watch-positive-control');
      await control.writeAsString('synthetic');
      var detected = false;
      for (var i = 0; i < 20 && !detected; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final events = await testControl.invokeListMethod<String>(
          'fileWatchEvents',
        );
        detected = events!.contains('wp02-watch-positive-control');
      }
      expect(
        detected,
        isTrue,
        reason: 'FileObserver must detect a known create',
      );
      await control.delete();
      await testControl.invokeMethod<void>('clearFileWatch');
      db.execute('CREATE TEMP TABLE temp_probe (value TEXT NOT NULL)');
      db.execute(
        "WITH RECURSIVE n(x) AS (VALUES(1) UNION ALL SELECT x+1 FROM n WHERE x<2048) INSERT INTO temp_probe SELECT 'wp02-profile-temp-sentinel' || hex(randomblob(1024)) FROM n",
      );
      db.execute('CREATE INDEX temp_probe_idx ON temp_probe(value)');
      expect(
        db.select('SELECT count(*) AS n FROM temp_probe').single['n'],
        2048,
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final created = await testControl.invokeListMethod<String>(
        'stopFileWatch',
      );
      expect(
        created,
        isEmpty,
        reason:
            'No app-private files should be created during the temp workload',
      );
      db.execute('DROP TABLE temp_probe');
      final wal = File('${file.path}-wal');
      expect(await wal.exists(), isTrue);
      expect(
        String.fromCharCodes(await wal.readAsBytes()),
        isNot(contains('wp02-android-synthetic-sentinel')),
      );
      expect(
        String.fromCharCodes(await file.readAsBytes()),
        isNot(contains('wp02-android-synthetic-sentinel')),
      );
      final shm = File('${file.path}-shm');
      if (await shm.exists()) {
        expect(
          String.fromCharCodes(await shm.readAsBytes()),
          isNot(contains('wp02-android-synthetic-sentinel')),
        );
      }
      db.close();
      final reopened = await store.open();
      expect(
        reopened.select('SELECT value FROM sample').single['value'],
        'wp02-android-synthetic-sentinel',
      );
      final drift = NativeDatabase.opened(reopened);
      await drift.ensureOpen(DriftProbeUser());
      expect(
        (await drift.runSelect('SELECT value FROM sample', [])).single['value'],
        'wp02-android-synthetic-sentinel',
      );
      await drift.close();
      final original = await file.readAsBytes();
      final simulatedSecrets = TestSecrets(null);
      final simulatedStore = EncryptedStore(file, simulatedSecrets);
      await expectLater(
        simulatedStore.open(),
        throwsA(isA<BootstrapFailure>()),
      );
      expect(await file.readAsBytes(), original);
      simulatedSecrets.value = key;
      final restored = await store.open();
      restored.close();
      final beforeWrongKey = await file.readAsBytes();
      simulatedSecrets.value = '1' * 64;
      await expectLater(
        simulatedStore.open(),
        throwsA(isA<BootstrapFailure>()),
      );
      expect(await file.readAsBytes(), beforeWrongKey);
      simulatedSecrets.value = key;
      // The profile APK uses a distinct app ID and test-only control. Expire
      // its Keystore alias while retaining the real encrypted envelope and DB.
      final failureType = await testControl.invokeMethod<String>('expireKey');
      expect(failureType, 'KeyExpiredException');
      final beforeInvalidation = await file.readAsBytes();
      await expectLater(store.open(), throwsA(isA<BootstrapFailure>()));
      expect(await file.readAsBytes(), beforeInvalidation);
      final corrupted = await file.readAsBytes();
      corrupted[100] ^= 0x80;
      await file.writeAsBytes(corrupted, flush: true);
      await expectLater(
        simulatedStore.open(),
        throwsA(isA<BootstrapFailure>()),
      );
      expect(await file.readAsBytes(), corrupted);
    } finally {
      await testControl.invokeMethod<void>('resetFixture');
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });
}
