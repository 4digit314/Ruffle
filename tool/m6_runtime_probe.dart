import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/app/router.dart';
import 'package:ruffle/app/ruffle_app.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/platform/media_playback.dart';
import 'package:ruffle/platform/media_api.g.dart';
import 'package:ruffle/security/admin_session.dart';

import 'm6_probe_support.dart';

class SyntheticCredential implements DeviceCredential {
  @override
  Future<CredentialResult> authenticate() async => CredentialResult.success;
}

class Lifecycle extends WidgetsBindingObserver {
  var backgrounds = 0;
  AppLifecycleState? state;
  @override
  void didChangeAppLifecycleState(AppLifecycleState next) {
    state = next;
    if (next == AppLifecycleState.paused) backgrounds++;
  }
}

Future<void> main() => runRuntimeProbe();

Future<void> runRuntimeProbe({Uint8List? fixture, int cycles = 3}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final frameworkErrors = <String>[];
  final originalErrorHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    frameworkErrors.add(details.exceptionAsString());
    originalErrorHandler?.call(details);
  };
  const control = MethodChannel('ruffle/m6_test');
  const platform = MethodChannel('ruffle/presentation');
  const probe = MethodChannel('ruffle/wp05');
  final lifecycle = Lifecycle();
  WidgetsBinding.instance.addObserver(lifecycle);
  try {
    final root = await getApplicationSupportDirectory();
    require(
      root.path.contains('/com.example.ruffle.m6release/'),
      'Isolated package required',
    );
    require(
      await control.invokeMethod<int>('physicalNetworkCount') == 0,
      'Device must have no physical networks',
    );
    final baseline = (await probe.invokeMapMethod<String, Object?>('inspect'))!;
    require(baseline['dndAccess'] == false, 'DND access must remain ungranted');
    final originals = <String, String?>{};
    for (final capability in [
      'brightness',
      'keepAwake',
      'orientation',
      'immersive',
    ]) {
      originals[capability] = await platform.invokeMethod<String>('capture', {
        'capability': capability,
      });
    }
    final admin = AdminSession(SyntheticCredential());
    final container = ProviderContainer(
      overrides: [adminSessionProvider.overrideWith((ref) => admin)],
    );
    runApp(
      UncontrolledProviderScope(container: container, child: const RuffleApp()),
    );
    var db = await container.read(applicationDatabaseProvider.future);
    await admin.authenticate();
    require(cycles >= 3 && cycles <= 30, 'Bounded memory-cycle count');
    final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    await db.adminMutations.execute((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('runtime','Synthetic offline release','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        [date],
      );
      await tx.execute(
        "INSERT INTO ticket_ranges VALUES ('runtime',0,101,102)",
      );
      if (fixture != null) {
        require(
          fixture.isNotEmpty && fixture.length <= 100 * 1024 * 1024,
          'Bounded 1080p fixture',
        );
        await tx.execute(
          "INSERT INTO media_assets (id,kind,byte_length,mime,width,height,duration_ms,state,created_at) VALUES ('m6-1080','video',?,'video/mp4',1920,1080,8000,'Importing',1)",
          [fixture.length],
        );
        for (var offset = 0; offset < fixture.length; offset += 256 * 1024) {
          await tx.execute("INSERT INTO media_chunks VALUES ('m6-1080',?,?)", [
            offset ~/ (256 * 1024),
            Uint8List.sublistView(
              fixture,
              offset,
              (offset + 256 * 1024).clamp(0, fixture.length),
            ),
          ]);
        }
        await tx.execute(
          "UPDATE media_assets SET state='Ready' WHERE id='m6-1080'",
        );
      }
    });
    await db.presentationDefaults.save(
      expectedVersion: 0,
      brightness: 75,
      audio: 0,
      options: const PresentationOptions(landscape: false, sound: false),
    );
    await db.mediaDefaults.replaceEventDefaults([
      DefaultEventMedia(
        role: 'background',
        position: 0,
        bundledKey: fixture == null ? 'ruffle.drift' : null,
        assetId: fixture == null ? null : 'm6-1080',
      ),
    ], expectedVersion: 0);
    final run = await db.enterPlay(
      (await db.playCatalog.lookup('runtime'))!,
      newRequestId(),
    );
    final router = container.read(routerProvider);
    router.go('/presentation/${run.id}');
    dynamic surface() =>
        (elementWhere((w) => w is MediaSurface) as StatefulElement?)?.state;
    Future<void> videoFrame() => waitUntil(
      () => (surface()?.player as MediaPlayback?)?.hasRenderedFrame == true,
      'rendered video',
    );
    await waitUntil(() => hasText('Spin'), 'offline presentation');
    await videoFrame();
    debugPrint(
      'M6_RUNTIME_FIXTURE video=${fixture == null ? 'bundled_720p' : 'encrypted_1080p'} bytes=${fixture?.length ?? 0} memory_cycles=$cycles',
    );
    debugPrint(
      'M6_RUNTIME_OFFLINE_PASS physical_networks=0 event_saved=true pool=2 video_rendered=true',
    );

    // A controlled whole-process comparison, not an exact codec allocation counter.
    for (var cycle = 0; cycle < cycles; cycle++) {
      await videoFrame();
      await Future<void>.delayed(const Duration(seconds: 3));
      debugPrint(
        'M6_RUNTIME_MEMORY cycle=$cycle phase=video_on values=${jsonEncode(await control.invokeMapMethod<String, String>('memory'))}',
      );
      await activate('Pause');
      await waitUntil(
        () => hasText('Resume') && surface()?.player == null,
        'decoder disposed',
      );
      await Future<void>.delayed(const Duration(seconds: 3));
      debugPrint(
        'M6_RUNTIME_MEMORY cycle=$cycle phase=video_off values=${jsonEncode(await control.invokeMapMethod<String, String>('memory'))}',
      );
      await activate('Resume');
      await waitUntil(() => hasText('Spin'), 'explicit Resume');
    }
    await activate('Spin');
    await waitUntil(() => hasText('Acknowledge result'), 'saved winner');
    final saved = (await db.presentationSnapshots.read(run.id))!;
    final ticket = saved.pendingTicket;
    final drawId = saved.pendingDrawId;
    require(
      ticket != null && drawId != null && saved.drawCount == 1,
      'One committed winner',
    );
    Future<void> preserved() async {
      db = await container.read(applicationDatabaseProvider.future);
      final current = (await db.presentationSnapshots.read(run.id))!;
      require(
        current.pendingTicket == ticket &&
            current.pendingDrawId == drawId &&
            current.drawCount == 1,
        'Winner identity preserved',
      );
      require(
        (await db.results.read(run.id))!.draws.length == 1,
        'No duplicate draw',
      );
    }

    Future<void> resume() async {
      await activate('Resume');
      await waitUntil(
        () => hasText('Acknowledge result'),
        'explicit Resume pending winner',
      );
      await preserved();
    }

    await activate('Pause');
    await waitUntil(() => hasText('Resume'), 'Paused');
    await Future<void>.delayed(const Duration(seconds: 2));
    require(
      (await db.presentationSnapshots.read(run.id))!.sessionMode == 'Paused',
      'No automatic resume',
    );
    await preserved();
    await resume();
    debugPrint('M6_RUNTIME_PAUSE_RESUME_PASS');
    // Exercise Android's real focus arbitration, with negligible app-local cue
    // gain. System volume and Bluetooth routing are never changed.
    await MediaHostApi().celebrate(.00001);
    await control.invokeMethod<void>('competeForAudioFocus');
    await waitUntil(() => hasText('Resume'), 'native audio focus loss pauses');
    await preserved();
    await control.invokeMethod<void>('releaseAudioFocus');
    await Future<void>.delayed(const Duration(seconds: 2));
    require(
      (await db.presentationSnapshots.read(run.id))!.sessionMode == 'Paused',
      'Focus return cannot automatically resume',
    );
    await resume();
    debugPrint(
      'M6_RUNTIME_AUDIO_FOCUS_PASS native_arbitration=true winner_preserved=true explicit_resume=true',
    );
    for (final rotation in [1, 0]) {
      debugPrint('M6_RUNTIME_HOST_ROTATE_$rotation');
      await waitUntil(() {
        final element = elementWhere((w) => w is PresentationScreen);
        if (element == null) return false;
        final size = MediaQuery.sizeOf(element);
        return rotation == 1
            ? size.width > size.height
            : size.height > size.width;
      }, 'actual rotated Flutter window');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await preserved();
      if (hasText('Resume')) await resume();
      debugPrint('M6_RUNTIME_ROTATE_${rotation}_PASS');
    }
    final before = lifecycle.backgrounds;
    final oldDb = db;
    debugPrint('M6_RUNTIME_HOST_HOME');
    await waitUntil(
      () =>
          lifecycle.backgrounds > before &&
          lifecycle.state == AppLifecycleState.resumed &&
          container.read(applicationForegroundProvider),
      'real Home and return',
    );
    await waitUntil(
      () => hasText('Resume'),
      'background requires explicit Resume',
    );
    await preserved();
    require(
      !identical(oldDb, db),
      'Background closed and reopened encrypted DB',
    );
    require(
      (await db.presentationSnapshots.read(run.id))!.sessionMode != 'Running',
      'Background cannot auto-resume',
    );
    await resume();
    debugPrint('M6_RUNTIME_HOME_PASS');
    debugPrint('M6_RUNTIME_HOST_BACK');
    await waitUntil(
      () => hasText('Stop presentation'),
      'Android Back confirmation',
    );
    await activate('Cancel');
    await preserved();
    debugPrint('M6_RUNTIME_BACK_CANCEL_PASS');
    await activate('Stop');
    await activate('Stop presentation');
    await waitUntil(() => hasText('Results'), 'saved Results');
    await preserved();
    require(
      (await db.presentationSnapshots.read(run.id))!.sessionId == null,
      'Stop cleared lease',
    );
    // Deliberately malformed Ready bytes are a synthetic decoder-fault fixture,
    // not a claim that the production import validator accepts malformed media.
    await admin.authenticate();
    final brokenBytes = Uint8List.fromList(
      utf8.encode('Synthetic decoder failure fixture'),
    );
    await db.adminMutations.execute((tx) async {
      await tx.execute(
        "INSERT INTO events VALUES ('broken','Synthetic media failure','org','',?,NULL,'UTC',0,'GB','city',0,2,'Open',0,NULL,0,1,1)",
        [date],
      );
      await tx.execute("INSERT INTO ticket_ranges VALUES ('broken',0,201,202)");
      await tx.execute(
        "INSERT INTO media_assets (id,kind,byte_length,mime,width,height,duration_ms,state,created_at) VALUES ('broken-video','video',?,'video/mp4',1280,720,1000,'Importing',1)",
        [brokenBytes.length],
      );
      await tx.execute("INSERT INTO media_chunks VALUES ('broken-video',0,?)", [
        brokenBytes,
      ]);
      await tx.execute(
        "UPDATE media_assets SET state='Ready' WHERE id='broken-video'",
      );
      await tx.execute(
        "INSERT INTO media_assignments VALUES ('event','broken','background',0,'broken-video',NULL,NULL)",
      );
    });
    final brokenRun = await db.enterPlay(
      (await db.playCatalog.lookup('broken'))!,
      newRequestId(),
    );
    router.go('/presentation/${brokenRun.id}');
    await waitUntil(
      () => hasText('Spin') && surface()?.failed == true,
      'real native parser failure and still fallback',
    );
    require(
      elementWhere(
            (w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName == 'assets/media/still.png',
          ) !=
          null,
      'Bundled still visible after media failure',
    );
    await activate('Spin');
    await waitUntil(
      () => hasText('Acknowledge result'),
      'drawing remains usable after decoder failure',
    );
    final brokenSaved = (await db.presentationSnapshots.read(brokenRun.id))!;
    require(
      brokenSaved.pendingTicket != null &&
          brokenSaved.drawCount == 1 &&
          surface()?.failed == true,
      'Failed media preserves committed winner',
    );
    await activate('Stop');
    await activate('Stop presentation');
    await waitUntil(() => hasText('Results'), 'failed-media Results');
    require(
      (await db.results.read(brokenRun.id))!.draws.single.ticket ==
          brokenSaved.pendingTicket,
      'Failed media did not redraw',
    );
    debugPrint(
      'M6_RUNTIME_MEDIA_FAILURE_PASS native_decoder_error=true bundled_still=true draws=1 winner_preserved=true',
    );
    final after = (await probe.invokeMapMethod<String, Object?>('inspect'))!;
    require(
      after['dndAccess'] == false &&
          after['dndFilter'] == baseline['dndFilter'],
      'Denied DND unchanged',
    );
    for (final entry in originals.entries) {
      require(
        await platform.invokeMethod<String>('capture', {
              'capability': entry.key,
            }) ==
            entry.value,
        'Owned ${entry.key} restored',
      );
    }
    require(
      await control.invokeMethod<int>('physicalNetworkCount') == 0,
      'Still offline',
    );
    require(
      frameworkErrors.isEmpty,
      'No Flutter framework errors: $frameworkErrors',
    );
    debugPrint(
      'M6_RUNTIME_PASS draws=1 winner_preserved=true owned_settings_restored=true dnd_denied=true physical_networks=0',
    );
  } catch (error, stack) {
    debugPrint('M6_RUNTIME_FAILED $error');
    debugPrintStack(stackTrace: stack);
  } finally {
    FlutterError.onError = originalErrorHandler;
    WidgetsBinding.instance.removeObserver(lifecycle);
  }
}
