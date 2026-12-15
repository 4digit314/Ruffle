import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/app/providers.dart';
import 'package:ruffle/features/media/application/media_library.dart';
import 'package:ruffle/features/media/platform/local_media_picker.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/platform/media_api.g.dart';
import 'package:ruffle/platform/media_playback.dart';
import 'package:ruffle/security/admin_session.dart';

import 'event_management_ui_test.dart' as fixture;
import 'm5_media_import_test.dart' show PaddedVideoSource;

/// Bounded 100-us histogram: no per-frame list grows during the soak.
class TimingHistogram {
  final bins = List<int>.filled(10001, 0);
  int count = 0, maximum = 0, overBudget = 0;
  void add(int microseconds) {
    bins[(microseconds ~/ 100).clamp(0, bins.length - 1)]++;
    count++;
    if (microseconds > maximum) maximum = microseconds;
    if (microseconds > 16667) overBudget++;
  }

  int percentile(double percentile) {
    final target = (count * percentile).ceil();
    var seen = 0;
    for (var index = 0; index < bins.length; index++) {
      seen += bins[index];
      if (seen >= target) return (index + 1) * 100;
    }
    return 0;
  }

  String summary() =>
      'count=$count p95_upper_us=${percentile(.95)} '
      'p99_upper_us=${percentile(.99)} max_us=$maximum over_60hz=$overBudget';
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const durationSeconds = int.fromEnvironment(
    'RUFFLE_M6_SOAK_SECONDS',
    defaultValue: 1800,
  );
  testWidgets('M6 encrypted video, wheel and 1000 draws soak', (tester) async {
    expect(durationSeconds, greaterThanOrEqualTo(30));
    const diagnostics = MethodChannel('ruffle/media_import');
    final directory = await (await getTemporaryDirectory()).createTemp(
      'ruffle-m6-soak-',
    );
    final admin = AdminSession(fixture.Credential());
    await admin.authenticate();
    final db = await ApplicationDatabase.open(
      directory: directory,
      keys: fixture.Keys(),
      session: admin,
    );
    ProviderContainer? container;
    String? session;
    final build = TimingHistogram(),
        raster = TimingHistogram(),
        span = TimingHistogram();
    var missed = 0, measure = false;
    void record(List<FrameTiming> frames) {
      if (!measure) return;
      for (final frame in frames) {
        build.add(frame.buildDuration.inMicroseconds);
        raster.add(frame.rasterDuration.inMicroseconds);
        span.add(frame.totalSpan.inMicroseconds);
        if (frame.buildDuration.inMicroseconds > 16667 ||
            frame.rasterDuration.inMicroseconds > 16667) {
          missed++;
        }
      }
    }

    SchedulerBinding.instance.addTimingsCallback(record);
    try {
      final metadata = (await diagnostics.invokeMapMethod<String, Object?>(
        'fixture',
        'drift',
      ))!;
      final originalLength = metadata['byteLength'] as int;
      metadata['byteLength'] = maximumImportBytes;
      final asset = await db.mediaLibrary.import(
        PaddedVideoSource(LocalMediaSource(metadata), originalLength),
      );
      final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
      await db.adminMutations.execute((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('m6','Synthetic M6 soak','org','',?,NULL,'UTC',0,'GB','city',0,1000,'Open',0,NULL,0,1,1)",
          [date],
        );
        await tx.execute("INSERT INTO ticket_ranges VALUES ('m6',0,1,100000)");
      });
      await db.presentationDefaults.save(
        expectedVersion: 0,
        brightness: 50,
        audio: 10,
        options: const PresentationOptions(landscape: false),
      );
      await db.mediaDefaults.replace(
        [DefaultEventMedia(role: 'background', position: 0, assetId: asset)],
        expectedVersion: 0,
        ownerType: 'event',
        ownerId: 'm6',
      );
      final init = Stopwatch()..start();
      final run = await db.enterPlay(
        (await db.playCatalog.lookup('m6'))!,
        newRequestId(),
      );
      init.stop();
      session = (await db.presentationSnapshots.read(run.id))!.sessionId!;
      debugPrint(
        'M6_INITIALISE pool=100000 elapsed_us=${init.elapsedMicroseconds}',
      );
      expect(init.elapsedMilliseconds, lessThanOrEqualTo(5000));
      container = ProviderContainer(
        overrides: [
          applicationDatabaseProvider.overrideWith((ref) async => db),
          adminSessionProvider.overrideWith((ref) => admin),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: PresentationScreen(runId: run.id)),
        ),
      );
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(MediaSurface).evaluate().isNotEmpty) {
          final dynamic surface = tester.state(find.byType(MediaSurface));
          if ((surface.player as MediaPlayback?)?.hasRenderedFrame == true) {
            break;
          }
        }
      }
      final dynamic surface = tester.state(find.byType(MediaSurface));
      expect((surface.player as MediaPlayback?)?.hasRenderedFrame, isTrue);
      final dynamic screen = tester.state(find.byType(PresentationScreen));
      screen.wheel.repeat();
      final draws = <int>[], tickets = <int>{};
      var peakPss = 0, minPss = 1 << 62, sampled = 0, nextSample = 0;
      final elapsed = Stopwatch()..start();
      measure = true;
      debugPrint(
        'M6_SOAK_STARTED seconds=$durationSeconds media_bytes=$maximumImportBytes original_video_bytes=$originalLength',
      );
      while (elapsed.elapsedMilliseconds < durationSeconds * 1000 ||
          draws.length < 1000) {
        if (draws.length < 1000 &&
            elapsed.elapsedMilliseconds >= draws.length * durationSeconds) {
          final snapshot = (await db.presentationSnapshots.read(run.id))!;
          final clock = Stopwatch()..start();
          final winner = await db.draws.draw(
            runId: run.id,
            sessionId: session,
            expectedVersion: snapshot.version,
            requestId: newRequestId(),
          );
          draws.add(clock.elapsedMicroseconds);
          expect(tickets.add(winner.ticket), isTrue);
          await db.draws.acknowledge(
            runId: run.id,
            sessionId: session,
            drawId: winner.id,
          );
          if (draws.length % 100 == 0) await MediaHostApi().celebrate(.05);
        }
        if (elapsed.elapsed.inSeconds >= nextSample) {
          expect(
            surface.failed,
            isFalse,
            reason: 'Encrypted video must remain active throughout soak',
          );
          expect(
            (surface.player as MediaPlayback?)?.playbackState,
            isNot('error'),
          );
          expect(
            (await db.presentationSnapshots.read(run.id))!.sessionMode,
            'Running',
          );
          final pss = (await diagnostics.invokeMethod<int>('memory'))!;
          if (pss > peakPss) peakPss = pss;
          if (pss < minPss) minPss = pss;
          sampled++;
          debugPrint(
            'M6_SOAK_SAMPLE second=${elapsed.elapsed.inSeconds} draws=${draws.length} pss_kib=$pss frames=${build.count}',
          );
          nextSample += 30;
        }
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      measure = false;
      screen.wheel.stop();
      draws.sort();
      final result = (await db.results.read(run.id))!;
      expect(result.draws, hasLength(1000));
      expect(result.draws.map((draw) => draw.ticket).toSet(), tickets);
      expect(build.count, greaterThan(100));
      debugPrint(
        'M6_SOAK_DRAW count=${draws.length} p50_us=${draws[499]} p95_us=${draws[949]} p99_us=${draws[989]} max_us=${draws.last}',
      );
      debugPrint('M6_SOAK_BUILD ${build.summary()}');
      debugPrint('M6_SOAK_RASTER ${raster.summary()}');
      debugPrint('M6_SOAK_SPAN ${span.summary()}');
      debugPrint(
        'M6_SOAK_MEMORY samples=$sampled min_pss_kib=$minPss max_sampled_pss_kib=$peakPss missed_frame_count=$missed',
      );
      expect(draws[949], lessThanOrEqualTo(250000));
      debugPrint('M6_SOAK_PASS elapsed_ms=${elapsed.elapsedMilliseconds}');
    } finally {
      measure = false;
      SchedulerBinding.instance.removeTimingsCallback(record);
      await tester.pumpWidget(const SizedBox.shrink());
      container?.dispose();
      if (session != null) await db.presentation.stop(session);
      await diagnostics.invokeMethod<void>('cancel');
      await db.close();
      admin.dispose();
      await directory.delete(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 45)));
}
