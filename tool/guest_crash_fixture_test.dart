import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/registration/application/guest_service.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';

const syntheticToken = '00000000-0000-4000-8000-000000000001';

class FixtureKeys implements DatabaseKeyStore {
  @override
  Future<String?> read() async => 'a' * 64;
  @override
  Future<void> write(String key) async {}
  @override
  Future<void> syncDirectory(String path) async {}
}

class FixtureSpace implements DatabaseSpaceProbe {
  @override
  Future<int> availableBytes(String path) async => 4000000000;
}

class FixtureCredential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

void main() {
  test('abrupt child process fixture', () async {
    final directory = Platform.environment['RUFFLE_CRASH_DIRECTORY']!;
    final phase = Platform.environment['RUFFLE_CRASH_PHASE']!;
    final db = await EncryptedDatabase.open(
      File('$directory/fixture.db'),
      FixtureKeys(),
      space: FixtureSpace(),
    );
    final session = AdminSession(FixtureCredential());
    await db.write(
      (tx) => tx.execute(
        "INSERT INTO events VALUES ('e','Synthetic event','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',2,1,'Open',0,NULL,0,1,1)",
      ),
    );
    if (phase == 'before_commit') {
      await db.write((tx) async {
        await tx.execute(
          "INSERT INTO guests VALUES (?, 'e', 'Synthetic guest', ?, 1, 1)",
          [syntheticToken, syntheticToken],
        );
        await tx.execute(
          "INSERT INTO guest_receipts VALUES (?, 'e', 'Synthetic guest')",
          [syntheticToken],
        );
        await tx.execute(
          'INSERT INTO pending_guest_confirmation VALUES (1,?)',
          [syntheticToken],
        );
        stdout.writeln('RUFFLE_CRASH_READY');
        await stdout.flush();
        exit(73);
      });
    } else {
      final service = GuestService(
        db,
        AdminMutationExecutor(db, session),
        now: () => DateTime.utc(2026),
      );
      await service.append('e', 'Synthetic guest', syntheticToken);
      stdout.writeln('RUFFLE_CRASH_READY');
      await stdout.flush();
      exit(73);
    }
  });
}
