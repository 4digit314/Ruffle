import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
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
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/security/admin_session.dart';

import 'event_management_ui_test.dart' as fixture;

class _Lifecycle extends WidgetsBindingObserver {
  int backgrounds = 0;
  AppLifecycleState? state;
  @override
  void didChangeAppLifecycleState(AppLifecycleState value) {
    state = value;
    if (value == AppLifecycleState.paused) backgrounds++;
  }
}

/// The host responds to M5_HOST markers using real Android window/lifecycle actions.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('pending winner survives actual Android interruptions', (
    tester,
  ) async {
    final directory = await (await getTemporaryDirectory()).createTemp(
      'ruffle-m5-interrupt-',
    );
    final admin = AdminSession(fixture.Credential());
    final keys = fixture.Keys();
    await admin.authenticate();
    var db = await ApplicationDatabase.open(
      directory: directory,
      keys: keys,
      session: admin,
    );
    const platform = MethodChannel('ruffle/presentation');
    const probe = MethodChannel('ruffle/wp05');
    final baselineProbe = (await probe.invokeMapMethod<String, Object?>(
      'inspect',
    ))!;
    expect(
      baselineProbe['dndAccess'],
      isFalse,
      reason: 'isolated app has no DND grant',
    );
    final originals = <String, String?>{};
    for (final name in [
      'brightness',
      'keepAwake',
      'orientation',
      'immersive',
    ]) {
      originals[name] = await platform.invokeMethod<String>('capture', {
        'capability': name,
      });
    }
    final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    await db.adminMutations.execute((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('interrupt','Synthetic interruption check','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        [date],
      );
      await tx.execute(
        "INSERT INTO ticket_ranges VALUES ('interrupt',0,101,102)",
      );
    });
    await db.presentationDefaults.save(
      expectedVersion: 0,
      brightness: 75,
      audio: 0,
      options: const PresentationOptions(landscape: false, sound: false),
    );
    await db.mediaDefaults.replaceEventDefaults(const [
      DefaultEventMedia(
        role: 'background',
        position: 0,
        bundledKey: 'ruffle.drift',
      ),
    ], expectedVersion: 0);
    final run = await db.enterPlay(
      (await db.playCatalog.lookup('interrupt'))!,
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
    final lifecycle = _Lifecycle();
    WidgetsBinding.instance.addObserver(lifecycle);
    Future<void> waitFor(bool Function() ready, String reason) async {
      for (var i = 0; i < 3000 && !ready(); i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ready(), isTrue, reason: reason);
    }

    Future<void> visible(String text) =>
        waitFor(() => find.text(text).evaluate().isNotEmpty, text);
    Future<void> foregroundStore() async {
      // Recents may background the app before Android reports multi-window.
      // Inspect the reopened provider only after lifecycle recovery completes.
      await waitFor(
        () => container.read(applicationForegroundProvider),
        'foreground store recovery',
      );
      db = await container.read(applicationDatabaseProvider.future);
      await tester.pump();
    }

    Future<void> preserved(int ticket, String drawId) async {
      await foregroundStore();
      final saved = (await db.presentationSnapshots.read(run.id))!;
      expect(saved.pendingTicket, ticket);
      expect(saved.pendingDrawId, drawId);
      expect(saved.drawCount, 1);
      expect((await db.results.read(run.id))!.draws, hasLength(1));
      expect(tester.takeException(), isNull);
    }

    Future<void> resume() async {
      await visible('Resume');
      final screen = tester.state(find.byType(PresentationScreen)) as dynamic;
      // Use the production command directly so failures retain their cause
      // instead of being reduced to the operator surface's generic message.
      await screen.commands.resume();
      await screen.perform(() async {});
      await visible('Acknowledge result');
    }

    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RuffleApp(),
        ),
      );
      await visible('Spin');
      await tester.tap(find.text('Spin'));
      await visible('Acknowledge result');
      final committed = (await db.presentationSnapshots.read(run.id))!;
      final ticket = committed.pendingTicket!;
      final drawId = committed.pendingDrawId!;
      debugPrint('M5_DND_DENIED_PASS');
      await tester.ensureVisible(find.text('Pause'));
      await tester.tap(find.text('Pause'));
      await visible('Resume');
      await tester.pump(const Duration(seconds: 2));
      for (final entry in originals.entries) {
        final current = await platform.invokeMethod<String>('capture', {
          'capability': entry.key,
        });
        debugPrint(
          'M5_PAUSED_WINDOW ${entry.key} original=${entry.value} current=$current',
        );
      }
      await resume();
      await preserved(ticket, drawId);
      debugPrint('M5_INITIAL_RESUME_PASS');
      for (final rotation in [0, 1]) {
        debugPrint('M5_HOST_ROTATE_$rotation');
        await waitFor(() {
          final size = MediaQuery.sizeOf(
            tester.element(find.byType(PresentationScreen)),
          );
          return rotation == 0
              ? size.height > size.width
              : size.width > size.height;
        }, 'actual rotated window');
        await tester.pump(const Duration(milliseconds: 500));
        await preserved(ticket, drawId);
        if (find.text('Resume').evaluate().isNotEmpty) await resume();
        debugPrint('M5_ROTATE_${rotation}_PASS');
      }
      if (const bool.fromEnvironment('RUFFLE_M5_SPLIT')) {
        debugPrint('M5_HOST_SPLIT');
        var multiWindow = false;
        for (var i = 0; i < 3000 && !multiWindow; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          multiWindow =
              (await probe.invokeMapMethod<String, Object?>(
                'inspect',
              ))!['multiWindow'] ==
              true;
        }
        expect(multiWindow, isTrue, reason: 'actual Android multi-window mode');
        await tester.pump(const Duration(milliseconds: 500));
        await preserved(ticket, drawId);
        debugPrint('M5_SPLIT_PASS');
        debugPrint('M5_HOST_FULLSCREEN');
        for (var i = 0; i < 3000 && multiWindow; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          multiWindow =
              (await probe.invokeMapMethod<String, Object?>(
                'inspect',
              ))!['multiWindow'] ==
              true;
        }
        expect(multiWindow, isFalse);
        await foregroundStore();
        await tester.pump(const Duration(milliseconds: 500));
        if (find.text('Resume').evaluate().isNotEmpty) await resume();
        await preserved(ticket, drawId);
      }
      for (final action in ['HOME', 'LOCK']) {
        final before = lifecycle.backgrounds;
        final prior = db;
        debugPrint('M5_HOST_$action');
        await waitFor(
          () =>
              lifecycle.backgrounds > before &&
              lifecycle.state == AppLifecycleState.resumed &&
              container.read(applicationForegroundProvider),
          'real $action background and return',
        );
        await visible('Resume');
        expect(
          identical(prior, db),
          isFalse,
          reason: 'background closes and reopens database',
        );
        expect(
          (await db.presentationSnapshots.read(run.id))!.sessionMode,
          isNot('Running'),
        );
        await preserved(ticket, drawId);
        await resume();
        await preserved(ticket, drawId);
        debugPrint('M5_${action}_PASS');
      }
      // Real Android Back must request confirmation rather than silently lose a winner.
      debugPrint('M5_HOST_BACK');
      await visible('Stop presentation');
      await tester.tap(find.text('Stop presentation'));
      await visible('Results');
      await preserved(ticket, drawId);
      expect((await db.presentationSnapshots.read(run.id))!.sessionId, isNull);
      final finalProbe = (await probe.invokeMapMethod<String, Object?>(
        'inspect',
      ))!;
      expect(finalProbe['dndAccess'], isFalse);
      expect(finalProbe['dndFilter'], baselineProbe['dndFilter']);
      for (final entry in originals.entries) {
        expect(
          await platform.invokeMethod<String>('capture', {
            'capability': entry.key,
          }),
          entry.value,
          reason: 'owned ${entry.key} restored',
        );
      }
      debugPrint('M5_INTERRUPTION_PASS');
    } finally {
      WidgetsBinding.instance.removeObserver(lifecycle);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
      admin.dispose();
      await directory.delete(recursive: true);
    }
  });
}
