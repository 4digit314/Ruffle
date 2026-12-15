import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/security/admin_session.dart';

import 'event_management_ui_test.dart' as fixture;

/// Physical touch and tablet-speaker observation; no accessibility service changes.
Future<void> checkOperator(WidgetTester tester) async {
  const automated = bool.fromEnvironment('RUFFLE_M5_AUTO_CONTROLS');
  final directory = await (await getTemporaryDirectory()).createTemp(
    'ruffle-m5-operator-',
  );
  final admin = AdminSession(fixture.Credential());
  final keys = fixture.Keys();
  await admin.authenticate();
  var db = await ApplicationDatabase.open(
    directory: directory,
    keys: keys,
    session: admin,
  );
  final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
  await db.adminMutations.execute((tx) async {
    await tx.execute(
      "INSERT INTO events VALUES ('operator','Galaxy speaker check','org','',?,NULL,'UTC',0,'GB','city',0,1,'Open',0,NULL,0,1,1)",
      [date],
    );
    await tx.execute("INSERT INTO ticket_ranges VALUES ('operator',0,101,101)");
  });
  await db.presentationDefaults.save(
    expectedVersion: 0,
    brightness: 75,
    audio: 50,
    options: const PresentationOptions(landscape: false),
  );
  await db.mediaDefaults.replaceEventDefaults(const [
    DefaultEventMedia(
      role: 'background',
      position: 0,
      bundledKey: 'ruffle.drift',
    ),
  ], expectedVersion: 0);
  final run = await db.enterPlay(
    (await db.playCatalog.lookup('operator'))!,
    newRequestId(),
  );
  var first = true;
  final container = ProviderContainer(
    overrides: [
      adminSessionProvider.overrideWith((ref) => admin),
      applicationDatabaseProvider.overrideWith((ref) async {
        if (first) {
          first = false;
          return db;
        }
        db = await ApplicationDatabase.open(
          directory: directory,
          keys: keys,
          session: admin,
        );
        await db.presentation.recover();
        return db;
      }),
    ],
  );
  final router = container.read(routerProvider);
  router.go('/presentation/${run.id}');
  final propagation = tester.binding.shouldPropagateDevicePointerEvents;
  tester.binding.shouldPropagateDevicePointerEvents = true;
  Future<void> waitFor(Finder finder) async {
    for (var i = 0; i < 6000 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsOneWidget);
  }

  try {
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    await waitFor(find.text('Spin'));
    debugPrint('M5_OPERATOR_READY');
    if (automated) {
      await tester.ensureVisible(find.text('Spin'));
      await tester.tap(find.text('Spin'));
    }
    await waitFor(find.text('Acknowledge result'));
    expect((await db.presentationSnapshots.read(run.id))!.pendingTicket, 101);
    debugPrint('M5_OPERATOR_COMMITTED');
    if (automated) {
      await tester.ensureVisible(find.text('Acknowledge result'));
      await tester.tap(find.text('Acknowledge result'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Controls'));
      await tester.pump();
      await tester.ensureVisible(find.text('Pause'));
      await tester.tap(find.text('Pause'));
    }
    await waitFor(find.text('Resume'));
    expect(
      (await db.presentationSnapshots.read(run.id))!.pendingTicket,
      isNull,
    );
    debugPrint('M5_OPERATOR_PAUSED');
    var resumed = false;
    if (automated) {
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.text('Resume'));
      for (var i = 0; i < 200 && !resumed; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        resumed =
            (await db.presentationSnapshots.read(run.id))?.sessionMode ==
            'Running';
      }
      expect(
        resumed,
        isTrue,
        reason: 'completed raffle presentation Resume must succeed',
      );
      await tester.tap(find.text('Controls'));
      await tester.pump();
      await tester.ensureVisible(find.text('Stop'));
      await tester.tap(find.text('Stop'));
      await waitFor(find.text('Stop presentation'));
      await tester.tap(find.text('Stop presentation'));
    }
    for (var i = 0; i < 6000 && find.text('Results').evaluate().isEmpty; i++) {
      final current = await db.presentationSnapshots.read(run.id);
      if (current?.sessionMode == 'Running') resumed = true;
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(resumed, isTrue, reason: 'Resume must succeed before Stop');
    // Resume and the confirmation dialog can both pass between observation
    // frames during normal touch. Verify the durable result after the operator
    // confirms the sequence rather than waiting for those transient widgets.
    await waitFor(find.text('Results'));
    final results = await db.results.read(run.id);
    expect(results!.draws.single.ticket, 101);
    expect((await db.presentationSnapshots.read(run.id))!.sessionId, isNull);
    debugPrint('M5_OPERATOR_PASS');
    if (const bool.fromEnvironment('RUFFLE_M5_CONTROLS_ONLY')) return;
    await admin.authenticate();
    router.go('/settings/media');
    await waitFor(find.text('Choose local media'));
    debugPrint('M5_PICKER_READY');
    var imported = false;
    for (var i = 0; i < 6000 && !imported; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      try {
        imported = (await db.mediaLibrary.list()).length == 1;
      } catch (_) {
        /* The picker deliberately backgrounds and reopens the guarded store. */
      }
    }
    expect(imported, isTrue);
    final media = (await db.mediaLibrary.list()).single;
    expect((media.kind, media.width, media.height), ('image', 1280, 720));
    debugPrint('M5_PICKER_PASS');
  } finally {
    tester.binding.shouldPropagateDevicePointerEvents = propagation;
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await db.close();
    admin.dispose();
    await directory.delete(recursive: true);
  }
}
