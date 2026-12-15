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
import 'package:ruffle/security/admin_session.dart';
import 'package:ruffle/security/platform_credential.dart';

import 'event_management_ui_test.dart' as fixture;

class _Backgrounds extends WidgetsBindingObserver {
  int count = 0;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) count++;
  }
}

/// Attended native credential/picker and physical Bluetooth disconnect check.
/// No credentials, headset identifiers or system volume are read by the test.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('attended M5 credential and audio acceptance stages', (
    tester,
  ) async {
    final directory = await (await getTemporaryDirectory()).createTemp(
      'ruffle-m5-credential-audio-',
    );
    const bluetoothOnly = bool.fromEnvironment('RUFFLE_M5_BLUETOOTH_ONLY');
    final keys = fixture.Keys();
    final bootstrap = AdminSession(fixture.Credential());
    await bootstrap.authenticate();
    var db = await ApplicationDatabase.open(
      directory: directory,
      keys: keys,
      session: bootstrap,
    );
    final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    await db.adminMutations.execute((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('audio','Synthetic Bluetooth check','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        [date],
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('audio',0,101,102)");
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
    await db.close();
    bootstrap.dispose();

    // Bootstrap creates synthetic content only. In the full check, admin actions
    // use the production Android credential adapter and app lifecycle. The optional
    // Bluetooth-only repeat skips the separately observed real credential flow.
    final admin = AdminSession(
      bluetoothOnly ? fixture.Credential() : const PlatformDeviceCredential(),
    );
    if (bluetoothOnly) await admin.authenticate();
    final container = ProviderContainer(
      overrides: [
        adminSessionProvider.overrideWith((ref) => admin),
        applicationDatabaseProvider.overrideWith((ref) async {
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
    router.go(bluetoothOnly ? '/home' : '/settings/media');
    final backgrounds = _Backgrounds();
    WidgetsBinding.instance.addObserver(backgrounds);
    final propagation = tester.binding.shouldPropagateDevicePointerEvents;
    tester.binding.shouldPropagateDevicePointerEvents = true;
    Future<void> visible(String text) async {
      for (var i = 0; i < 6000 && find.text(text).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(text), findsOneWidget);
    }

    const platform = MethodChannel('ruffle/presentation');
    const probe = MethodChannel('ruffle/wp05');
    final originals = <String, String?>{};
    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RuffleApp(),
        ),
      );
      if (!bluetoothOnly) {
        await visible('Unlock admin');
        db = await container.read(applicationDatabaseProvider.future);
        expect(admin.isAuthorized, isFalse);
        await expectLater(
          () => db.mediaLibrary.list(),
          throwsA(isA<AdminAuthenticationRequired>()),
        );
        debugPrint('M5_REAL_ADMIN_READY');
        var authenticated = false;
        var imported = false;
        for (var i = 0; i < 9000 && !imported; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (!container.read(applicationForegroundProvider)) continue;
          db = await container.read(applicationDatabaseProvider.future);
          if (admin.isAuthorized && !authenticated) {
            authenticated = true;
            debugPrint('M5_REAL_ADMIN_PASS');
          }
          if (admin.isAuthorized) {
            imported = (await db.mediaLibrary.list()).length == 1;
          }
        }
        expect(authenticated, isTrue, reason: 'native credential success');
        expect(
          imported,
          isTrue,
          reason: 'real picker import after authentication',
        );
        final media = (await db.mediaLibrary.list()).single;
        expect((media.kind, media.width, media.height), ('image', 1280, 720));
        await visible('Media imported and ready');
        debugPrint('M5_REAL_CREDENTIAL_PICKER_PASS');
      }

      db = await container.read(applicationDatabaseProvider.future);
      final baseline = (await probe.invokeMapMethod<String, Object?>(
        'inspect',
      ))!;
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
      final run = await db.enterPlay(
        (await db.playCatalog.lookup('audio'))!,
        newRequestId(),
      );
      router.go('/presentation/${run.id}');
      await visible('Spin');
      expect(
        admin.isAuthorized,
        isFalse,
        reason: 'Play route invalidates admin grant',
      );
      debugPrint('M5_BLUETOOTH_SPIN_READY');
      await visible('Acknowledge result');
      final saved = (await db.presentationSnapshots.read(run.id))!;
      expect(saved.sessionMode, 'Running');
      final ticket = saved.pendingTicket!;
      final drawId = saved.pendingDrawId!;
      // Let the cue complete before the operator removes the Bluetooth route.
      await tester.pump(const Duration(seconds: 3));
      final before = backgrounds.count;
      debugPrint('M5_BLUETOOTH_DISCONNECT_READY');
      await visible('Audio interrupted. Check speaker routing, then Resume.');
      await visible('Resume');
      expect(
        backgrounds.count,
        before,
        reason: 'disconnect without app background',
      );
      expect(container.read(applicationForegroundProvider), isTrue);
      final paused = (await db.presentationSnapshots.read(run.id))!;
      expect(paused.sessionMode, 'Paused');
      expect(paused.pendingTicket, ticket);
      expect(paused.pendingDrawId, drawId);
      expect(paused.drawCount, 1);
      for (final entry in originals.entries) {
        expect(
          await platform.invokeMethod<String>('capture', {
            'capability': entry.key,
          }),
          entry.value,
          reason: 'owned ${entry.key} restored after audio interruption',
        );
      }
      debugPrint('M5_BLUETOOTH_PAUSE_PASS');
      await tester.pump(const Duration(seconds: 2));
      expect(
        (await db.presentationSnapshots.read(run.id))!.sessionMode,
        'Paused',
      );
      await tester.tap(find.text('Resume'));
      await visible('Acknowledge result');
      expect(
        (await db.presentationSnapshots.read(run.id))!.sessionMode,
        'Running',
      );
      await tester.ensureVisible(find.text('Stop'));
      await tester.tap(find.text('Stop'));
      await visible('Stop presentation');
      await tester.tap(find.text('Stop presentation'));
      await visible('Results');
      final stopped = (await db.presentationSnapshots.read(run.id))!;
      expect(stopped.pendingTicket, ticket);
      expect(stopped.pendingDrawId, drawId);
      expect(stopped.sessionId, isNull);
      expect((await db.results.read(run.id))!.draws, hasLength(1));
      final after = (await probe.invokeMapMethod<String, Object?>('inspect'))!;
      expect(after['dndAccess'], baseline['dndAccess']);
      expect(after['dndFilter'], baseline['dndFilter']);
      for (final entry in originals.entries) {
        expect(
          await platform.invokeMethod<String>('capture', {
            'capability': entry.key,
          }),
          entry.value,
        );
      }
      expect(tester.takeException(), isNull);
      debugPrint('M5_BLUETOOTH_PASS');
    } catch (error, stack) {
      debugPrint('M5_CREDENTIAL_AUDIO_FAILURE $error\n$stack');
      rethrow;
    } finally {
      tester.binding.shouldPropagateDevicePointerEvents = propagation;
      WidgetsBinding.instance.removeObserver(backgrounds);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
      admin.dispose();
      await directory.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('RUFFLE_MANUAL_DEVICE'));
}
