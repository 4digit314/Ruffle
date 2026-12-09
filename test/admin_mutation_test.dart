import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';

class Keys implements DatabaseKeyStore {
  String? key;
  @override
  Future<String?> read() async => key;
  @override
  Future<void> write(String value) async {
    key = value;
  }

  @override
  Future<void> syncDirectory(String path) async {}
}

class Space implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String directory) async => 4 * 1024 * 1024 * 1024;
}

class Credential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

void main() {
  test(
    'protected transaction rejects direct calls and rolls back after lock',
    () async {
      final dir = await Directory.systemTemp.createTemp('ruffle-admin-');
      final db = await EncryptedDatabase.open(
        File('${dir.path}/test.db'),
        Keys(),
        space: Space(),
      );
      final session = AdminSession(Credential());
      addTearDown(() async {
        session.dispose();
        await db.close();
        await dir.delete(recursive: true);
      });
      final executor = AdminMutationExecutor(db, session);
      Future<void> insert(AuthorizedTransaction tx) => tx.execute(
        "INSERT INTO audit_entries(action,actor_mode,utc_ms,payload_json) VALUES('synthetic','admin',1,'{}')",
      );
      expect(
        () => executor.execute(insert),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      expect(await session.authenticate(), CredentialResult.success);
      await expectLater(
        executor.execute((tx) async {
          await insert(tx);
          session.lock();
          await insert(tx);
        }),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      final rows = await db.write(
        (tx) => tx.select('SELECT action FROM audit_entries'),
      );
      expect(rows, isEmpty);
      await session.authenticate();
      await executor.execute(insert);
      expect(
        await db.write((tx) => tx.select('SELECT action FROM audit_entries')),
        hasLength(1),
      );
    },
  );
}
