import 'dart:async';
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
  CredentialResult result = CredentialResult.success;
  int calls = 0;
  @override
  Future<CredentialResult> authenticate() async {
    calls++;
    return result;
  }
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
      var now = Duration.zero;
      final credential = Credential();
      final session = AdminSession(credential, now: () => now);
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
      // Reauthentication creates a different grant; work from the prior
      // session must roll back even when the new session is already active.
      await expectLater(
        executor.execute((tx) async {
          await insert(tx);
          session.lock();
          await session.authenticate();
        }),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      expect(
        await db.write((tx) => tx.select('SELECT action FROM audit_entries')),
        hasLength(1),
      );
      final started = Completer<void>();
      final release = Completer<void>();
      final blocker = db.write((tx) async {
        started.complete();
        await release.future;
      });
      await started.future;
      final queued = expectLater(
        executor.execute(insert),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      session.lock();
      await session.authenticate();
      release.complete();
      await blocker;
      await queued;
      now = const Duration(seconds: 119);
      await executor.execute(insert);
      now = const Duration(seconds: 120);
      expect(session.isAuthorized, isFalse);
      expect(
        () => executor.execute(insert),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      await session.authenticate();
      expect(session.isAuthorized, isTrue);
      var called = false;
      credential.result = CredentialResult.cancelled;
      await expectLater(
        executor.executeWithFreshAuthentication((tx) async {
          called = true;
        }),
        throwsA(isA<AdminAuthenticationRequired>()),
      );
      expect(called, isFalse);
      expect(session.isAuthorized, isFalse);
      credential.result = CredentialResult.success;
      final previousCalls = credential.calls;
      await executor.executeWithFreshAuthentication(insert);
      expect(credential.calls, previousCalls + 1);
      await executor.executeWithFreshAuthentication(insert);
      expect(credential.calls, previousCalls + 2);
    },
  );
}
