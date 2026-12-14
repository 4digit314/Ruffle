import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/events/application/event_lifecycle_service.dart';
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
  Future<int> availableBytes(String directory) async => 4000000000;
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
  test('lifecycle batches authenticate, reject stale selection atomically, and preserve locks', () async {
    final directory = await Directory.systemTemp.createTemp('ruffle-wp11-');
    final db = await EncryptedDatabase.open(
      File('${directory.path}/events.db'),
      Keys(),
      space: Space(),
    );
    final credential = Credential();
    final session = AdminSession(credential);
    addTearDown(() async {
      session.dispose();
      await db.close();
      await directory.delete(recursive: true);
    });
    await db.write((tx) async {
      for (final id in ['a', 'b']) {
        await tx.execute(
          "INSERT INTO events VALUES (?,?,'organiser','','2026-01-01','12:00','UTC',0,'GB','London',10,1,'Open',0,NULL,0,1,1)",
          [id, id],
        );
      }
      await tx.execute("UPDATE events SET locked_at=1 WHERE id='b'");
      await tx.execute(
        "INSERT INTO raffle_runs VALUES ('run','b',1,1,1,NULL,1,'hash','{}',1,1)",
      );
      await tx.execute(
        "INSERT INTO draws VALUES ('draw','run',0,7,'request',2,3)",
      );
    });
    final service = EventLifecycleService(
      AdminMutationExecutor(db, session),
      now: () => DateTime.utc(2026),
    );
    Future<List<Map<String, Object?>>> rows() => db.write(
      (tx) => tx.select(
        'SELECT id,lifecycle,archived,locked_at,version FROM events ORDER BY id',
      ),
    );
    await expectLater(
      service.apply(LifecycleAction.close, [
        const SelectedEvent('a', 0),
        const SelectedEvent('b', 1),
      ]),
      throwsA(
        isA<LifecycleException>().having(
          (e) => e.failure,
          'failure',
          LifecycleFailure.stale,
        ),
      ),
    );
    expect((await rows()).map((e) => e['lifecycle']), ['Open', 'Open']);
    expect(
      await db.write((tx) => tx.select('SELECT * FROM audit_entries')),
      isEmpty,
    );
    await service.apply(LifecycleAction.close, [
      const SelectedEvent('a', 0),
      const SelectedEvent('b', 0),
    ]);
    expect(credential.calls, 2);
    expect((await rows()).map((e) => e['lifecycle']), ['Closed', 'Closed']);
    credential.result = CredentialResult.cancelled;
    await expectLater(
      service.apply(LifecycleAction.reopen, [const SelectedEvent('b', 1)]),
      throwsA(isA<AdminAuthenticationRequired>()),
    );
    expect((await rows()).last['lifecycle'], 'Closed');
    credential.result = CredentialResult.success;
    await service.apply(LifecycleAction.reopen, [const SelectedEvent('b', 1)]);
    await service.apply(LifecycleAction.archive, [const SelectedEvent('b', 2)]);
    await service.apply(LifecycleAction.unarchive, [
      const SelectedEvent('b', 3),
    ]);
    final b = (await rows()).last;
    expect(b['locked_at'], 1);
    expect(b['lifecycle'], 'Open');
    expect(b['version'], 4);
    final draws = await db.write((tx) => tx.select('SELECT * FROM draws'));
    expect(draws, hasLength(1));
    expect(draws.single['ticket_number'], 7);
    expect(draws.single['reveal_ack_at'], 3);
    final runs = await db.write((tx) => tx.select('SELECT * FROM raffle_runs'));
    expect(runs.single['draw_count'], 1);
    expect(runs.single['version'], 1);
    await db.write(
      (tx) => tx.execute(
        "CREATE TRIGGER fail_second_audit BEFORE INSERT ON audit_entries WHEN NEW.event_id='b' BEGIN SELECT RAISE(ABORT, 'synthetic failure'); END",
      ),
    );
    await expectLater(
      service.apply(LifecycleAction.archive, [
        const SelectedEvent('a', 1),
        const SelectedEvent('b', 4),
      ]),
      throwsA(anything),
    );
    final afterFailure = await rows();
    expect(afterFailure.map((e) => e['archived']), [0, 0]);
    expect(afterFailure.map((e) => e['version']), [1, 4]);
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO presentation_sessions VALUES ('session','run','Paused',0,0,1)",
      );
    });
    await expectLater(
      service.apply(LifecycleAction.close, [const SelectedEvent('b', 4)]),
      throwsA(
        isA<LifecycleException>().having(
          (e) => e.failure,
          'failure',
          LifecycleFailure.activePresentation,
        ),
      ),
    );
    expect((await rows()).last['lifecycle'], 'Open');

    expect(
      () => service.apply(LifecycleAction.close, []),
      throwsA(isA<LifecycleException>()),
    );
    expect(
      () => service.apply(LifecycleAction.close, [
        const SelectedEvent('b', 4),
        const SelectedEvent('b', 4),
      ]),
      throwsA(isA<LifecycleException>()),
    );
    await expectLater(
      service.apply(LifecycleAction.reopen, [
        const SelectedEvent('a', 1),
        const SelectedEvent('b', 4),
      ]),
      throwsA(
        isA<LifecycleException>().having(
          (e) => e.failure,
          'failure',
          LifecycleFailure.invalidState,
        ),
      ),
    );
    expect((await rows()).map((e) => e['lifecycle']), ['Closed', 'Open']);

    expect(
      await db.write((tx) => tx.select('SELECT * FROM audit_entries')),
      hasLength(5),
    );
  });
}
