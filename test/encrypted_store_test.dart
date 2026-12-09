import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/feasibility/encrypted_store.dart';

class MemorySecrets implements SecretStore {
  String? value;
  bool failRead = false;
  bool failWrite = false;
  bool failSync = false;

  @override
  Future<String?> read() async {
    if (failRead) throw StateError('injected read failure');
    return value;
  }

  @override
  Future<void> write(String secret) async {
    if (failWrite) throw StateError('injected write failure');
    value = secret;
  }

  @override
  Future<void> syncDirectory(String path) async {
    if (failSync) throw StateError('injected directory sync failure');
  }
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
  late Directory dir;
  late File file;
  late MemorySecrets secrets;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ruffle-wp02-');
    file = File('${dir.path}/probe.db');
    secrets = MemorySecrets();
  });
  tearDown(() async => dir.delete(recursive: true));

  test(
    'survives reopen and refuses missing or wrong keys without replacement',
    () async {
      final store = EncryptedStore(file, secrets);
      final db = await store.open();
      db.execute('CREATE TABLE proof (value TEXT NOT NULL)');
      db.execute("INSERT INTO proof VALUES ('wp02-synthetic-sentinel')");
      db.close();
      final bytes = await file.readAsBytes();
      expect(
        String.fromCharCodes(bytes),
        isNot(contains('wp02-synthetic-sentinel')),
      );
      final key = secrets.value!;
      secrets.value = null;
      await expectLater(store.open(), throwsA(isA<BootstrapFailure>()));
      expect(await file.readAsBytes(), bytes);
      secrets.value = '1' * 64;
      await expectLater(store.open(), throwsA(isA<BootstrapFailure>()));
      expect(await file.readAsBytes(), bytes);
      secrets.value = key;
      final reopened = await store.open();
      expect(
        reopened.select('SELECT value FROM proof').single['value'],
        'wp02-synthetic-sentinel',
      );
      reopened.close();
    },
  );

  test(
    'rejects authenticated page damage without replacing the file',
    () async {
      final store = EncryptedStore(file, secrets);
      final db = await store.open();
      db.execute('CREATE TABLE proof (value TEXT)');
      db.execute("INSERT INTO proof VALUES ('synthetic')");
      db.close();
      final bytes = await file.readAsBytes();
      bytes[100] ^= 0x80;
      await file.writeAsBytes(bytes, flush: true);
      await expectLater(store.open(), throwsA(isA<BootstrapFailure>()));
      expect(await file.readAsBytes(), bytes);
    },
  );

  test('secure-store failures never create or replace a database', () async {
    secrets.failWrite = true;
    await expectLater(
      EncryptedStore(file, secrets).open(),
      throwsA(isA<BootstrapFailure>()),
    );
    expect(await file.exists(), isFalse);
    secrets.failWrite = false;
    final db = await EncryptedStore(file, secrets).open();
    db.close();
    final bytes = await file.readAsBytes();
    secrets.failRead = true;
    await expectLater(
      EncryptedStore(file, secrets).open(),
      throwsA(isA<BootstrapFailure>()),
    );
    expect(await file.readAsBytes(), bytes);
  });

  test('reuses an existing key after interrupted bootstrap', () async {
    secrets.value = '2' * 64;
    final db = await EncryptedStore(file, secrets).open();
    db.close();
    expect(secrets.value, '2' * 64);
    final reopened = await EncryptedStore(file, secrets).open();
    reopened.close();
  });

  test('concurrent first opens share one persisted secret', () async {
    final first = EncryptedStore(file, secrets);
    final second = EncryptedStore(file, secrets);
    final databases = await Future.wait([first.open(), second.open()]);
    databases[0].execute('CREATE TABLE concurrent_proof (id INTEGER)');
    databases[0].close();
    databases[1].close();
    final reopened = await first.open();
    expect(
      reopened.select(
        "SELECT name FROM sqlite_master WHERE name='concurrent_proof'",
      ),
      hasLength(1),
    );
    reopened.close();
  });

  test('resumes an empty or committed bootstrap stage without replacing unknown data', () async {
    secrets.value = '3' * 64;
    final stage = File('${file.path}.wp02-stage');
    await stage.create();
    final db = await EncryptedStore(file, secrets).open();
    db.close();
    await file.rename(stage.path);
    final resumed = await EncryptedStore(file, secrets).open();
    resumed.close();
    expect(await stage.exists(), isFalse);
    await file.delete();
    final unknown = [83, 81, 76, 105, 116, 101, 0, 12];
    await stage.writeAsBytes(unknown);
    await expectLater(
      EncryptedStore(file, secrets).open(),
      throwsA(isA<BootstrapFailure>()),
    );
    expect(await stage.readAsBytes(), unknown);
    expect(await file.exists(), isFalse);
  });

  test('orphaned final and stage sidecars block fresh creation', () async {
    secrets.value = '4' * 64;
    for (final suffix in [
      '-wal',
      '-shm',
      '-journal',
      '.wp02-stage-wal',
      '.wp02-stage-shm',
      '.wp02-stage-journal',
    ]) {
      final orphan = File('${file.path}$suffix');
      await orphan.writeAsBytes([7, 8, 9]);
      await expectLater(
        EncryptedStore(file, secrets).open(),
        throwsA(isA<BootstrapFailure>()),
      );
      expect(await file.exists(), isFalse);
      expect(await orphan.readAsBytes(), [7, 8, 9]);
      await orphan.delete();
    }
  });

  test('publication sync failure blocks open and is retried', () async {
    secrets.failSync = true;
    final store = EncryptedStore(file, secrets);
    await expectLater(store.open(), throwsA(isA<BootstrapFailure>()));
    expect(await file.exists(), isTrue);
    final original = await file.readAsBytes();
    await expectLater(store.open(), throwsA(isA<BootstrapFailure>()));
    expect(await file.readAsBytes(), original);
    secrets.failSync = false;
    final db = await store.open();
    db.close();
  });

  test(
    'Drift reads and writes through the encrypted native connection',
    () async {
      final raw = await EncryptedStore(file, secrets).open();
      final executor = NativeDatabase.opened(raw);
      await executor.ensureOpen(DriftProbeUser());
      await executor.runCustom(
        'CREATE TABLE drift_proof (value TEXT NOT NULL)',
      );
      await executor.runInsert('INSERT INTO drift_proof VALUES (?)', [
        'drift-synthetic',
      ]);
      expect(
        (await executor.runSelect(
          'SELECT value FROM drift_proof',
          [],
        )).single['value'],
        'drift-synthetic',
      );
      await executor.close();
      final reopened = await EncryptedStore(file, secrets).open();
      expect(
        reopened.select('SELECT value FROM drift_proof').single['value'],
        'drift-synthetic',
      );
      reopened.close();
    },
  );
}
