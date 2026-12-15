import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';
import 'package:ruffle/features/raffle/application/presentation_commands.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';

import 'presentation_coordinator_test.dart' as platform_fixture;

import 'package:ruffle/features/raffle/application/presentation_snapshot.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';

import 'guest_service_test.dart' as fixture;

const runId = '00000000-0000-4000-8000-000000000001';
const firstId = '00000000-0000-4000-8000-000000000002';
const secondId = '00000000-0000-4000-8000-000000000003';
const thirdId = '00000000-0000-4000-8000-000000000004';
const fourthId = '00000000-0000-4000-8000-000000000005';

class LostReplyDraw implements DrawCommandPort {
  LostReplyDraw(this.inner);
  final DrawService inner;
  bool loseReply = true;
  final requests = <String>[];
  @override
  Future<DrawResult> draw({
    required String runId,
    required String sessionId,
    required int expectedVersion,
    required String requestId,
  }) async {
    requests.add(requestId);
    final result = await inner.draw(
      runId: runId,
      sessionId: sessionId,
      expectedVersion: expectedVersion,
      requestId: requestId,
    );
    if (loseReply) {
      loseReply = false;
      throw StateError('Simulated lost response');
    }
    return result;
  }

  @override
  Future<void> acknowledge({
    required String runId,
    required String sessionId,
    required String drawId,
  }) => inner.acknowledge(runId: runId, sessionId: sessionId, drawId: drawId);
}

class DelayedDraw implements DrawCommandPort {
  DelayedDraw(this.inner);
  final DrawService inner;
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<DrawResult> draw({
    required String runId,
    required String sessionId,
    required int expectedVersion,
    required String requestId,
  }) async {
    entered.complete();
    await release.future;
    return inner.draw(
      runId: runId,
      sessionId: sessionId,
      expectedVersion: expectedVersion,
      requestId: requestId,
    );
  }

  @override
  Future<void> acknowledge({
    required String runId,
    required String sessionId,
    required String drawId,
  }) => inner.acknowledge(runId: runId, sessionId: sessionId, drawId: drawId);
}

void main() {
  late Directory directory;
  late EncryptedDatabase db;
  late fixture.Keys keys;
  late DrawService service;
  var foreground = true;
  setUp(() async {
    foreground = true;
    directory = await Directory.systemTemp.createTemp('ruffle-draw-');
    keys = fixture.Keys();
    db = await EncryptedDatabase.open(
      File('${directory.path}/data.db'),
      keys,
      space: fixture.Space(),
    );
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('e','Synthetic','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,3,'Open',0,NULL,0,1,1)",
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,103)");
    });
    await RaffleStartService(
      db,
      now: () => DateTime.utc(2026),
    ).start('e', 0, runId);
    await db.write(
      (tx) => tx.execute(
        "INSERT INTO presentation_sessions VALUES ('session',?,'Running',1,0,1)",
        [runId],
      ),
    );
    service = DrawService(
      db,
      now: () => DateTime.utc(2026),
      foreground: () => foreground,
      sample: (remaining) => 0,
    );
  });
  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test(
    'presentation commands retry the same committed draw after a lost reply',
    () async {
      final port = LostReplyDraw(service);
      final coordinator = PresentationCoordinator(
        db,
        platform_fixture.WindowDevice(),
      );
      var generated = 0;
      final commands = PresentationCommands(
        runId: runId,
        sessionId: 'session',
        draws: port,
        snapshots: PresentationSnapshotService(db),
        presentation: coordinator,
        newRequestId: () {
          generated++;
          return firstId;
        },
      );
      final first = commands.spin();
      await expectLater(commands.spin(), throwsStateError);
      await expectLater(first, throwsStateError);
      expect(commands.hasUnresolvedDraw, isTrue);
      await expectLater(commands.pause(), throwsStateError);
      final result = await commands.spin();
      expect(result.ticket, 101);
      expect(port.requests, [firstId, firstId]);
      expect(generated, 1);
      expect(commands.hasUnresolvedDraw, isFalse);
      await expectLater(commands.spin(), throwsStateError);
      await commands.acknowledge();
      await commands.pause();
      await commands.resume();
      await commands.stop();
      await expectLater(commands.spin(), throwsStateError);
      final rows = await db.write(
        (tx) => tx.select('SELECT COUNT(*) AS n FROM draws WHERE run_id=?', [
          runId,
        ]),
      );
      expect(rows.single['n'], 1);
    },
  );

  test('pause waits for an accepted draw and blocks new commands', () async {
    final port = DelayedDraw(service);
    final coordinator = PresentationCoordinator(
      db,
      platform_fixture.WindowDevice(),
    );
    final commands = PresentationCommands(
      runId: runId,
      sessionId: 'session',
      draws: port,
      snapshots: PresentationSnapshotService(db),
      presentation: coordinator,
      newRequestId: () => firstId,
    );
    final first = commands.spin();
    await port.entered.future;
    final pause = commands.pause();
    await expectLater(commands.spin(), throwsStateError);
    final before = await db.write(
      (tx) => tx.select('SELECT mode FROM presentation_sessions WHERE id=?', [
        'session',
      ]),
    );
    expect(before.single['mode'], 'Running');
    port.release.complete();
    expect((await first).ticket, 101);
    await pause;
    final after = await db.write(
      (tx) => tx.select('SELECT mode FROM presentation_sessions WHERE id=?', [
        'session',
      ]),
    );
    expect(after.single['mode'], 'Paused');
    final snapshot = await PresentationSnapshotService(db).read(runId);
    expect(snapshot!.pendingDrawId, firstId);
  });

  test('draws are idempotent, unique, acknowledged and exhausted', () async {
    final first = await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 0,
      requestId: firstId,
    );
    expect((first.ticket, first.ordinal, first.acknowledged), (101, 0, false));
    final retry = await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 0,
      requestId: firstId,
    );
    expect(retry.ticket, first.ticket);
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 1,
        requestId: firstId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.conflict,
        ),
      ),
    );
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 1,
        requestId: secondId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.pending,
        ),
      ),
    );
    await service.acknowledge(
      runId: runId,
      sessionId: 'session',
      drawId: firstId,
    );
    await service.acknowledge(
      runId: runId,
      sessionId: 'session',
      drawId: firstId,
    );
    expect(
      (await service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      )).acknowledged,
      isTrue,
    );
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 1,
        requestId: secondId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.stale,
        ),
      ),
    );
    final second = await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 2,
      requestId: secondId,
    );
    await service.acknowledge(
      runId: runId,
      sessionId: 'session',
      drawId: secondId,
    );
    final third = await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 4,
      requestId: thirdId,
    );
    await service.acknowledge(
      runId: runId,
      sessionId: 'session',
      drawId: thirdId,
    );
    expect({first.ticket, second.ticket, third.ticket}, {101, 102, 103});
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 6,
        requestId: fourthId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.complete,
        ),
      ),
    );
    final rows = await db.write(
      (tx) => tx.select(
        "SELECT action FROM audit_entries WHERE action IN ('draw_commit','draw_ack')",
      ),
    );
    expect(rows, hasLength(6));
  });

  test(
    'simultaneous requests serialize and failure rolls back pool and receipt',
    () async {
      await db.write(
        (tx) => tx.execute(
          "CREATE TRIGGER fail_synthetic_draw BEFORE INSERT ON draws BEGIN SELECT RAISE(ABORT,'synthetic failure'); END",
        ),
      );
      await expectLater(
        service.draw(
          runId: runId,
          sessionId: 'session',
          expectedVersion: 0,
          requestId: firstId,
        ),
        throwsA(anything),
      );
      final pool = await db.write(
        (tx) => tx.select(
          'SELECT ticket_number FROM remaining_tickets WHERE run_id=? ORDER BY position',
          [runId],
        ),
      );
      expect(pool.map((row) => row['ticket_number']), [101, 102, 103]);
      await db.write((tx) => tx.execute('DROP TRIGGER fail_synthetic_draw'));
      final results = await Future.wait([
        service
            .draw(
              runId: runId,
              sessionId: 'session',
              expectedVersion: 0,
              requestId: firstId,
            )
            .then((_) => true, onError: (_) => false),
        service
            .draw(
              runId: runId,
              sessionId: 'session',
              expectedVersion: 0,
              requestId: secondId,
            )
            .then((_) => true, onError: (_) => false),
      ]);
      expect(results.where((value) => value), hasLength(1));
      final count = await db.write(
        (tx) => tx.select('SELECT COUNT(*) AS n FROM draws WHERE run_id=?', [
          runId,
        ]),
      );
      expect(count.single['n'], 1);
    },
  );

  test(
    'acknowledgement failure rolls back both result and pending pointer',
    () async {
      await service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      );
      await db.write(
        (tx) => tx.execute(
          "CREATE TRIGGER fail_ack BEFORE INSERT ON audit_entries WHEN NEW.action='draw_ack' BEGIN SELECT RAISE(ABORT,'synthetic failure'); END",
        ),
      );
      await expectLater(
        service.acknowledge(
          runId: runId,
          sessionId: 'session',
          drawId: firstId,
        ),
        throwsA(anything),
      );
      final pending = (await PresentationSnapshotService(db).read(runId))!;
      expect(pending.pendingDrawId, firstId);
      expect(pending.drawCount, 1);
      await db.write((tx) => tx.execute('DROP TRIGGER fail_ack'));
      await service.acknowledge(
        runId: runId,
        sessionId: 'session',
        drawId: firstId,
      );
      expect(
        (await PresentationSnapshotService(db).read(runId))!.pendingDrawId,
        isNull,
      );
    },
  );

  test(
    'acknowledgement rejects corruption without hiding the pending draw',
    () async {
      await service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      );
      await db.write(
        (tx) => tx.execute(
          'UPDATE remaining_tickets SET ticket_number=999 WHERE run_id=? AND position=0',
          [runId],
        ),
      );
      await expectLater(
        service.acknowledge(
          runId: runId,
          sessionId: 'session',
          drawId: firstId,
        ),
        throwsA(
          isA<DrawException>().having(
            (error) => error.failure,
            'failure',
            DrawFailure.corrupt,
          ),
        ),
      );
      final row = await db.write(
        (tx) =>
            tx.select('SELECT reveal_ack_at FROM draws WHERE id=?', [firstId]),
      );
      expect(row.single['reveal_ack_at'], isNull);
    },
  );

  test('requires a live matching lease and rejects damaged pools', () async {
    foreground = false;
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.unavailable,
        ),
      ),
    );
    foreground = true;
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'wrong',
        expectedVersion: 0,
        requestId: firstId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.unavailable,
        ),
      ),
    );
    await db.write(
      (tx) => tx.execute(
        'DELETE FROM remaining_tickets WHERE run_id=? AND position=1',
        [runId],
      ),
    );
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.corrupt,
        ),
      ),
    );
    final count = await db.write(
      (tx) => tx.select('SELECT COUNT(*) AS n FROM draws'),
    );
    expect(count.single['n'], 0);
  });
  test(
    'all small-pool sample sequences produce distinct complete permutations',
    () async {
      await db.write(
        (tx) => tx.execute(
          "UPDATE presentation_sessions SET mode='Stopped',is_foreground=0 WHERE id='session'",
        ),
      );
      var number = 100;
      String uuid() =>
          '00000000-0000-4000-8000-${(number++).toString().padLeft(12, '0')}';
      List<List<int>> choices(int size) => size == 0
          ? [<int>[]]
          : [
              for (var pick = 0; pick < size; pick++)
                for (final tail in choices(size - 1)) [pick, ...tail],
            ];
      var permutations = 1;
      for (var size = 1; size <= 4; size++) {
        permutations *= size;
        final outcomes = <String>{};
        final eligible = {
          for (var ticket = 101; ticket <= 100 + size; ticket++) ticket,
        };
        for (final sequence in choices(size)) {
          final id = uuid();
          final event = 'e$number';
          final session = 's$number';
          await db.write((tx) async {
            await tx.execute(
              "INSERT INTO events VALUES (?, 'Synthetic', 'org', '', '2026-01-01', NULL, 'UTC', 0, 'GB', 'city', 0, ?, 'Open', 0, NULL, 0, 1, 1)",
              [event, size],
            );
            await tx.execute('INSERT INTO ticket_ranges VALUES (?,0,101,?)', [
              event,
              100 + size,
            ]);
          });
          await RaffleStartService(
            db,
            now: () => DateTime.utc(2026),
          ).start(event, 0, id);
          await db.write(
            (tx) => tx.execute(
              "INSERT INTO presentation_sessions VALUES (?,?,'Running',1,0,1)",
              [session, id],
            ),
          );
          final picks = List<int>.of(sequence);
          final drawer = DrawService(
            db,
            now: () => DateTime.utc(2026),
            foreground: () => true,
            sample: (_) => picks.removeAt(0),
          );
          final winners = <int>[];
          for (var ordinal = 0; ordinal < size; ordinal++) {
            final request = uuid();
            final result = await drawer.draw(
              runId: id,
              sessionId: session,
              expectedVersion: ordinal * 2,
              requestId: request,
            );
            winners.add(result.ticket);
            final pool = await db.write(
              (tx) => tx.select(
                'SELECT position,ticket_number FROM remaining_tickets WHERE run_id=? ORDER BY position',
                [id],
              ),
            );
            expect(
              pool.map((row) => row['position']),
              List.generate(size - ordinal - 1, (index) => index),
            );
            final remaining = pool
                .map((row) => row['ticket_number'] as int)
                .toSet();
            expect(remaining.intersection(winners.toSet()), isEmpty);
            expect({...remaining, ...winners}, eligible);
            expect(remaining.length + winners.length, size);
            await drawer.acknowledge(
              runId: id,
              sessionId: session,
              drawId: request,
            );
          }
          expect(winners.toSet(), eligible);
          outcomes.add(winners.join(','));
          await db.write(
            (tx) => tx.execute(
              "UPDATE presentation_sessions SET mode='Stopped',is_foreground=0 WHERE id=?",
              [session],
            ),
          );
        }
        expect(outcomes, hasLength(permutations));
      }
    },
  );
  test(
    'same-token concurrent retries return one durable winner after reopen',
    () async {
      final results = await Future.wait([
        service.draw(
          runId: runId,
          sessionId: 'session',
          expectedVersion: 0,
          requestId: firstId,
        ),
        service.draw(
          runId: runId,
          sessionId: 'session',
          expectedVersion: 0,
          requestId: firstId,
        ),
      ]);
      expect(results.map((value) => value.ticket).toSet(), {101});
      await db.close();
      db = await EncryptedDatabase.open(
        File('${directory.path}/data.db'),
        keys,
        space: fixture.Space(),
      );
      service = DrawService(
        db,
        now: () => DateTime.utc(2026),
        foreground: () => foreground,
        sample: (_) => 0,
      );
      final retry = await service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      );
      expect((retry.ticket, retry.acknowledged), (101, false));
      await expectLater(
        service.draw(
          runId: runId,
          sessionId: 'session',
          expectedVersion: 1,
          requestId: secondId,
        ),
        throwsA(
          isA<DrawException>().having(
            (e) => e.failure,
            'failure',
            DrawFailure.pending,
          ),
        ),
      );
      await service.acknowledge(
        runId: runId,
        sessionId: 'session',
        drawId: firstId,
      );
      expect(
        (await service.draw(
          runId: runId,
          sessionId: 'session',
          expectedVersion: 2,
          requestId: secondId,
        )).ticket,
        103,
      );
    },
  );
  test('missing historical retry intent blocks another draw', () async {
    await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 0,
      requestId: firstId,
    );
    await service.acknowledge(
      runId: runId,
      sessionId: 'session',
      drawId: firstId,
    );
    await db.write((tx) async {
      await tx.execute('DROP TRIGGER draw_intents_no_delete');
      await tx.execute('DELETE FROM draw_intents WHERE request_id=?', [
        firstId,
      ]);
    });
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 2,
        requestId: secondId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.corrupt,
        ),
      ),
    );
    final rows = await db.write(
      (tx) =>
          tx.select('SELECT COUNT(*) AS n FROM draws WHERE run_id=?', [runId]),
    );
    expect(rows.single['n'], 1);
  });
  test('unselected corrupt ticket blocks drawing and presentation', () async {
    await db.write(
      (tx) => tx.execute(
        'UPDATE remaining_tickets SET ticket_number=999 WHERE run_id=? AND position=2',
        [runId],
      ),
    );
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.corrupt,
        ),
      ),
    );
    expect(await PresentationSnapshotService(db).read(runId), isNull);
  });

  test('damaged frozen eligibility blocks drawing and presentation', () async {
    await db.write((tx) async {
      await tx.execute('DROP TRIGGER run_snapshot_immutable');
      await tx.execute(
        "UPDATE raffle_runs SET eligibility_hash='damaged' WHERE id=?",
        [runId],
      );
    });
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.corrupt,
        ),
      ),
    );
    expect(await PresentationSnapshotService(db).read(runId), isNull);
  });

  test('out-of-range ticket in a dense pool is rejected before draw', () async {
    await db.write(
      (tx) => tx.execute(
        'UPDATE remaining_tickets SET ticket_number=999 WHERE run_id=? AND position=0',
        [runId],
      ),
    );
    await expectLater(
      service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      ),
      throwsA(
        isA<DrawException>().having(
          (e) => e.failure,
          'failure',
          DrawFailure.corrupt,
        ),
      ),
    );
    final rows = await db.write(
      (tx) =>
          tx.select('SELECT COUNT(*) AS n FROM draws WHERE run_id=?', [runId]),
    );
    expect(rows.single['n'], 0);
  });
  test(
    'draws from the maximum pool without losing remaining tickets',
    () async {
      const maxRun = '00000000-0000-4000-8000-000000000099';
      await db.write((tx) async {
        await tx.execute(
          "UPDATE presentation_sessions SET mode='Stopped',is_foreground=0 WHERE id='session'",
        );
        await tx.execute(
          "INSERT INTO events VALUES ('maximum','Synthetic','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
        );
        await tx.execute(
          "INSERT INTO ticket_ranges VALUES ('maximum',0,1,100000)",
        );
      });
      await RaffleStartService(
        db,
        now: () => DateTime.utc(2026),
      ).start('maximum', 0, maxRun);
      await db.write(
        (tx) => tx.execute(
          "INSERT INTO presentation_sessions VALUES ('max-session',?,'Running',1,0,1)",
          [maxRun],
        ),
      );
      final result = await service.draw(
        runId: maxRun,
        sessionId: 'max-session',
        expectedVersion: 0,
        requestId: firstId,
      );
      expect(result.ticket, 1);
      final pool = await db.write(
        (tx) => tx.select(
          'SELECT COUNT(*) AS n,MIN(position) AS lo,MAX(position) AS hi FROM remaining_tickets WHERE run_id=?',
          [maxRun],
        ),
      );
      expect(
        (pool.single['n'], pool.single['lo'], pool.single['hi']),
        (99999, 0, 99998),
      );
      final first = await db.write(
        (tx) => tx.select(
          'SELECT ticket_number FROM remaining_tickets WHERE run_id=? AND position=0',
          [maxRun],
        ),
      );
      expect(first.single['ticket_number'], 100000);
    },
  );
  test(
    'presentation reads durable pending result and rejects inconsistent state',
    () async {
      final snapshots = PresentationSnapshotService(db);
      final initial = (await snapshots.read(runId))!;
      expect(
        (
          initial.eventName,
          initial.drawCount,
          initial.prizeCount,
          initial.pendingTicket,
        ),
        ('Synthetic', 0, 3, null),
      );
      await service.draw(
        runId: runId,
        sessionId: 'session',
        expectedVersion: 0,
        requestId: firstId,
      );
      final pending = (await snapshots.read(runId))!;
      expect((pending.drawCount, pending.pendingTicket), (1, 101));
      await service.acknowledge(
        runId: runId,
        sessionId: 'session',
        drawId: firstId,
      );
      final acknowledged = (await snapshots.read(runId))!;
      expect((acknowledged.drawCount, acknowledged.pendingTicket), (1, null));
      await db.write(
        (tx) => tx.execute("UPDATE events SET lifecycle='Closed' WHERE id='e'"),
      );
      expect(await snapshots.read(runId), isNull);
    },
  );

  test('presentation does not show a damaged pending result', () async {
    final snapshots = PresentationSnapshotService(db);
    await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 0,
      requestId: firstId,
    );
    await db.write(
      (tx) =>
          tx.execute('UPDATE draws SET reveal_ack_at=5 WHERE id=?', [firstId]),
    );
    expect(await snapshots.read(runId), isNull);
  });
  test('presentation does not display an ineligible damaged ticket', () async {
    final snapshots = PresentationSnapshotService(db);
    await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 0,
      requestId: firstId,
    );
    await db.write((tx) async {
      await tx.execute('DROP TRIGGER draws_immutable');
      await tx.execute('UPDATE draws SET ticket_number=999 WHERE id=?', [
        firstId,
      ]);
    });
    expect(await snapshots.read(runId), isNull);
  });
  test('presentation rejects an inconsistent remaining pool', () async {
    final snapshots = PresentationSnapshotService(db);
    await service.draw(
      runId: runId,
      sessionId: 'session',
      expectedVersion: 0,
      requestId: firstId,
    );
    await db.write(
      (tx) => tx.execute(
        'DELETE FROM remaining_tickets WHERE run_id=? AND position=0',
        [runId],
      ),
    );
    expect(await snapshots.read(runId), isNull);
  });
}
