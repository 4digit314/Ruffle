import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/storage.dart';
import 'package:ruffle/features/raffle/application/draw_service.dart';
import 'package:ruffle/features/raffle/application/raffle_results.dart';
import 'package:ruffle/features/raffle/application/raffle_start_service.dart';
import 'package:ruffle/features/events/application/event_lifecycle_service.dart';
import 'package:ruffle/security/admin_mutation_executor.dart';
import 'package:ruffle/security/admin_session.dart';
import 'package:ruffle/presentation/presentation_coordinator.dart';

import 'guest_service_test.dart' as fixture;
import 'presentation_coordinator_test.dart' as platform_fixture;

const run = '00000000-0000-4000-8000-000000000001';
const request = '00000000-0000-4000-8000-000000000002';

void main() {
  late Directory dir;
  late EncryptedDatabase db;
  late DrawService draws;
  late RaffleResultsService results;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ruffle-results-');
    db = await EncryptedDatabase.open(
      File('${dir.path}/data.db'),
      fixture.Keys(),
      space: fixture.Space(),
    );
    await db.write((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('e','Synthetic','org','','2026-01-01',NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,101,102)");
    });
    await RaffleStartService(
      db,
      now: () => DateTime.utc(2026),
    ).start('e', 0, run);
    await db.write(
      (tx) => tx.execute(
        "INSERT INTO presentation_sessions VALUES ('session',?,'Running',1,0,1)",
        [run],
      ),
    );
    draws = DrawService(
      db,
      now: () => DateTime.utc(2026),
      foreground: () => true,
      sample: (_) => 0,
    );
    results = RaffleResultsService(db);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<void> draw() => draws.draw(
    runId: run,
    sessionId: 'session',
    expectedVersion: 0,
    requestId: request,
  );

  test('results preserve pending status, history and prizes through Stop, close and archive', () async {
    expect((await results.read(run))!.draws, isEmpty);
    await draw();
    final pending = (await results.read(run))!;
    expect(pending.draws.single.ticket, 101);
    expect(pending.draws.single.acknowledged, isFalse);
    expect(pending.remainingPrizes, 1);
    expect(pending.canResume, isTrue);
    await PresentationCoordinator(
      db,
      platform_fixture.Device(),
    ).stop('session');
    final admin = AdminSession(fixture.Credential());
    addTearDown(admin.dispose);
    await admin.authenticate();
    final lifecycle = EventLifecycleService(
      AdminMutationExecutor(db, admin),
      now: () => DateTime.utc(2026),
    );
    await lifecycle.apply(LifecycleAction.close, [const SelectedEvent('e', 1)]);
    await lifecycle.apply(LifecycleAction.archive, [
      const SelectedEvent('e', 2),
    ]);
    final closed = (await results.read(run))!;
    expect(closed.draws.single.id, request);
    expect(closed.draws.single.acknowledged, isFalse);
    expect(closed.canResume, isFalse);
    await lifecycle.apply(LifecycleAction.reopen, [
      const SelectedEvent('e', 3),
    ]);
    await lifecycle.apply(LifecycleAction.unarchive, [
      const SelectedEvent('e', 4),
    ]);
    expect((await results.read(run))!.canResume, isTrue);
    final resumed = await RaffleStartService(
      db,
      now: () => DateTime.utc(2027),
    ).start('e', 5, '00000000-0000-4000-8000-000000000099');
    expect(resumed.id, run);
    expect(resumed.resumed, isTrue);
    final state = await db.write(
      (tx) => tx.select(
        'SELECT draw_count,pending_draw_id FROM raffle_runs WHERE id=?',
        [run],
      ),
    );
    expect(state.single['draw_count'], 1);
    expect(state.single['pending_draw_id'], request);
  });

  test('complete acknowledged history cannot resume', () async {
    await draw();
    await draws.acknowledge(runId: run, sessionId: 'session', drawId: request);
    const next = '00000000-0000-4000-8000-000000000003';
    await draws.draw(
      runId: run,
      sessionId: 'session',
      expectedVersion: 2,
      requestId: next,
    );
    expect((await results.read(run))!.canResume, isTrue);
    await draws.acknowledge(runId: run, sessionId: 'session', drawId: next);
    final saved = (await results.read(run))!;
    expect(saved.draws.map((draw) => draw.ticket), [101, 102]);
    expect(saved.remainingPrizes, 0);
    expect(saved.canResume, isFalse);
  });

  test(
    'damaged pool or pending linkage never produces a results display',
    () async {
      await draw();
      await db.write(
        (tx) => tx.execute(
          'UPDATE raffle_runs SET pending_draw_id=NULL WHERE id=?',
          [run],
        ),
      );
      expect(await results.read(run), isNull);
      await db.write((tx) async {
        await tx.execute(
          'UPDATE raffle_runs SET pending_draw_id=? WHERE id=?',
          [request, run],
        );
        await tx.execute(
          'UPDATE remaining_tickets SET position=2 WHERE run_id=?',
          [run],
        );
      });
      expect(await results.read(run), isNull);
      expect(await results.read('missing'), isNull);
    },
  );
}
