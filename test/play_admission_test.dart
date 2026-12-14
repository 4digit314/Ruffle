import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/security/admin_session.dart';

import 'guest_recovery_ui_test.dart' as fixtures;

void main() {
  test('competing first starts leave the losing event unlocked', () async {
    final dir = await Directory.systemTemp.createTemp('ruffle-admission-');
    final admin = AdminSession(fixtures.Credential());
    await admin.authenticate();
    final db = await ApplicationDatabase.open(
      directory: dir,
      keys: fixtures.Keys(),
      session: admin,
      space: fixtures.Space(),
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
    final losingEvent = await db.playCatalog.lookup('two');
    expect(losingEvent, isNotNull);
    expect(losingEvent!.runId, isNull);
  });
}
