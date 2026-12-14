import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_recovery_ui_test.dart' as fixtures;
import 'presentation_coordinator_test.dart' as platform_fixture;

void main() {
  test(
    'committed first Play can retry before a presentation lease exists',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'ruffle-admission-retry-',
      );
      final admin = AdminSession(fixtures.Credential());
      await admin.authenticate();
      final db = await ApplicationDatabase.open(
        directory: dir,
        keys: fixtures.Keys(),
        session: admin,
        space: fixtures.Space(),
        platform: platform_fixture.WindowDevice(),
      );
      addTearDown(() async {
        await db.close();
        admin.dispose();
        await dir.delete(recursive: true);
      });
      final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
      await db.adminMutations.execute((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('e','Synthetic','org','',?,NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
          [date],
        );
        await tx.execute("INSERT INTO ticket_ranges VALUES ('e',0,1,2)");
      });
      final event = (await db.playCatalog.lookup('e'))!;
      const request = '00000000-0000-4000-8000-000000000004';
      await db.raffleStart.start(
        'e',
        event.version,
        request,
        requireAndroidPlayback: true,
      );
      final before = await db.presentationSnapshots.read(request);
      expect(before?.sessionId, isNull);
      final retry = await db.enterPlay(event, request);
      expect(retry.id, request);
      expect(retry.resumed, isTrue);
      final after = await db.presentationSnapshots.read(request);
      expect(after?.sessionMode, 'Running');
      expect(after?.drawCount, 0);
    },
  );
  test('competing first starts leave the losing event unlocked', () async {
    final dir = await Directory.systemTemp.createTemp('ruffle-admission-');
    final admin = AdminSession(fixtures.Credential());
    await admin.authenticate();
    final db = await ApplicationDatabase.open(
      directory: dir,
      keys: fixtures.Keys(),
      session: admin,
      space: fixtures.Space(),
      platform: platform_fixture.WindowDevice(),
    );
    addTearDown(() async {
      await db.close();
      admin.dispose();
      await dir.delete(recursive: true);
    });
    final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    await db.adminMutations.execute((tx) async {
      for (final id in ['one', 'two']) {
        await tx.execute(
          "INSERT INTO events VALUES (?,?,'org','',?,NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
          [id, id, date],
        );
        await tx.execute('INSERT INTO ticket_ranges VALUES (?,0,1,1)', [id]);
      }
    });
    final one = (await db.playCatalog.lookup('one'))!;
    final two = (await db.playCatalog.lookup('two'))!;
    final first = db.enterPlay(one, '00000000-0000-4000-8000-000000000001');
    final second = db.enterPlay(two, '00000000-0000-4000-8000-000000000002');
    final rejected = expectLater(second, throwsStateError);
    final started = await first;
    await rejected;
    expect(started.id, '00000000-0000-4000-8000-000000000001');
    final retry = await db.enterPlay(
      one,
      '00000000-0000-4000-8000-000000000001',
    );
    expect(retry.id, started.id);
    expect(retry.resumed, isTrue);
    await expectLater(
      db.enterPlay(one, '00000000-0000-4000-8000-000000000003'),
      throwsStateError,
    );
    final recovered = await db.presentationSnapshots.read(started.id);
    expect(recovered?.drawCount, 0);
    expect(recovered?.sessionMode, 'Running');
    final losingEvent = await db.playCatalog.lookup('two');
    expect(losingEvent, isNotNull);
    expect(losingEvent!.runId, isNull);
  });
}
