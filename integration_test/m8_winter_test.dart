import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ruffle/app/application_database.dart';
import 'package:ruffle/app/database_provider.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/winter_scene.dart';
import 'package:ruffle/features/raffle/application/media_defaults_service.dart';
import 'package:ruffle/features/raffle/application/presentation_options.dart';
import 'package:ruffle/features/raffle/application/presentation_snapshot.dart';
import 'package:ruffle/features/raffle/application/request_id.dart';
import 'package:ruffle/features/raffle/presentation/media_surface.dart';
import 'package:ruffle/features/raffle/presentation/presentation_screen.dart';
import 'package:ruffle/security/admin_session.dart';

import 'event_management_ui_test.dart' as fixture;
import 'm8_library_checks.dart';

const control = MethodChannel('ruffle/m8_test');
void event(String name, [Map<String, dynamic> data = const {}]) {
  // Recoverable records contain synthetic measurements only.
  debugPrintSynchronously('M8_EVENT ${jsonEncode({'event': name, ...data})}');
}

Future<Map<String, dynamic>> snapshot() async => Map<String, dynamic>.from(
  (await control.invokeMapMethod<String, dynamic>('snapshot'))!,
);
List<dynamic> views(Map<String, dynamic> data) =>
    data['views'] as List<dynamic>;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('M8 isolated winter hybrid lifecycle and presentation', (
    tester,
  ) async {
    const seconds = int.fromEnvironment('RUFFLE_M8_SECONDS', defaultValue: 60);
    expect(seconds, inInclusiveRange(15, 1800));
    final directory = await (await getTemporaryDirectory()).createTemp(
      'm8-winter-',
    );
    final admin = AdminSession(fixture.Credential());
    await admin.authenticate();
    final db = await ApplicationDatabase.open(
      directory: directory,
      keys: fixture.Keys(),
      session: admin,
      space: fixture.Space(),
    );
    String? session;
    final smoke = <String, dynamic>{};
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsOneWidget);
    }

    Future<Map<String, dynamic>> waitForNative() async {
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final data = await snapshot();
        if (views(data).length == 1 &&
            (views(data).single['draws'] as num) > 2) {
          return data;
        }
      }
      throw StateError('Compose winter did not draw');
    }

    Future<void> preview(
      WinterPreset preset, {
      bool paused = false,
      bool reduced = false,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaSurface(
            key: ValueKey(preset),
            db: db,
            runId: '',
            sessionId: '',
            paused: paused,
            entries: [PresentationMedia(0, null, preset.key, 'bundled', null)],
            options: PresentationOptions(reducedMotion: reduced, sound: false),
          ),
        ),
      ),
    );
    final frames = <FrameTiming>[];
    int totalFrames = 0, slowFrames = 0;
    void timings(List<FrameTiming> batch) {
      totalFrames += batch.length;
      slowFrames += batch
          .where((f) => f.totalSpan.inMicroseconds > 16667)
          .length;
      frames.addAll(batch);
      if (frames.length > 4096) frames.removeRange(0, frames.length - 4096);
    }

    try {
      if (const bool.fromEnvironment('RUFFLE_M8_LIBRARY')) {
        await checkLibrary(tester, smoke);
        await admin.authenticate();
      }
      for (final preset in WinterPreset.values) {
        await preview(preset);
        final first = await waitForNative();
        expect(views(first).single['particles'], preset.density);
        await tester.pump(const Duration(seconds: 1));
        final later = await snapshot();
        expect(
          views(later).single['draws'],
          greaterThan(views(first).single['draws']),
        );
        smoke[preset.key] = later;
        event('capture', {'name': preset.name});
        await tester.pump(const Duration(seconds: 2));
      }
      await preview(WinterPreset.quietNight, paused: true);
      await tester.pump(const Duration(milliseconds: 300));
      final paused = await snapshot();
      await tester.pump(const Duration(seconds: 1));
      final stillPaused = await snapshot();
      expect(views(stillPaused).single['active'], false);
      expect(views(stillPaused).single['draws'], views(paused).single['draws']);
      smoke['pause'] = true;
      await preview(WinterPreset.quietNight);
      await tester.pump(const Duration(seconds: 1));
      final resumed = await snapshot();
      expect(
        views(resumed).single['draws'],
        greaterThan(views(paused).single['draws']),
      );
      smoke['resume'] = true;
      event('background', {});
      final roundTrip = Map<String, dynamic>.from(
        (await control.invokeMapMethod('backgroundRoundTrip'))!,
      );
      expect(
        views(Map<String, dynamic>.from(roundTrip['during'])).single['active'],
        false,
      );
      final beforeDraws =
          views(Map<String, dynamic>.from(roundTrip['before'])).single['draws']
              as num;
      final duringDraws =
          views(Map<String, dynamic>.from(roundTrip['during'])).single['draws']
              as num;
      expect(duringDraws - beforeDraws, lessThanOrEqualTo(2));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        final current = views(await snapshot()).single;
        if (current['active'] == true && current['draws'] > duringDraws) break;
      }
      final afterBackground = await snapshot();
      event('backgroundResult', {
        'lifecycle': tester.binding.lifecycleState?.name,
        'snapshot': afterBackground,
      });
      expect(views(afterBackground).single['active'], true);
      expect(views(afterBackground).single['draws'], greaterThan(duringDraws));
      smoke['backgroundRoundTrip'] = roundTrip;
      await preview(WinterPreset.quietNight, reduced: true);
      await tester.pump(const Duration(seconds: 1));
      expect(views(await snapshot()), isEmpty);
      expect(find.byType(AndroidView), findsNothing);
      smoke['reducedMotion'] = true;
      await preview(WinterPreset.evening);
      await waitForNative();
      await control.invokeMethod<void>('disposeEffects');
      await preview(WinterPreset.evening, paused: true);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(AndroidView), findsNothing);
      expect(views(await snapshot()), isEmpty);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is WinterSnowPainter,
        ),
        findsOneWidget,
      );
      final fallback =
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) => w is CustomPaint && w.painter is WinterSnowPainter,
                    ),
                  )
                  .painter!
              as WinterSnowPainter;
      final fallbackPhase = fallback.time.value;
      await preview(WinterPreset.evening);
      await tester.pump(const Duration(seconds: 1));
      expect(fallback.time.value, greaterThan(fallbackPhase));
      smoke['adapterLossFallback'] = true;
      await tester.pumpWidget(const SizedBox());
      for (final orientation in ['portrait', 'landscape']) {
        event('orientation', {'name': orientation});
        // Screenshot transfer and host ADB rotation are asynchronous. Wait for
        // the actual viewport rather than racing a fixed two-second delay.
        var rotated = false;
        for (var attempt = 0; attempt < 120; attempt++) {
          await tester.pump(const Duration(milliseconds: 250));
          final size = tester.view.physicalSize;
          rotated = orientation == 'landscape'
              ? size.width > size.height
              : size.height > size.width;
          if (rotated) break;
        }
        expect(rotated, isTrue, reason: 'Actual Android viewport must rotate');
        await preview(WinterPreset.blueHour);
        await tester.pump(const Duration(seconds: 2));
        final data = await waitForNative();
        final view = views(data).single;
        expect(
          orientation == 'landscape'
              ? view['width'] > view['height']
              : view['height'] > view['width'],
          true,
        );
        smoke[orientation] = data;
        event('capture', {'name': orientation});
        await tester.pump(const Duration(seconds: 2));
      }
      await tester.pumpWidget(const SizedBox());
      await admin.authenticate();
      final date = DateTime.now().toUtc().toIso8601String().substring(0, 10);
      await db.adminMutations.execute((tx) async {
        await tx.execute(
          "INSERT INTO events VALUES ('m8','Synthetic winter raffle','org','',?,NULL,'UTC',0,'GB','city',0,1000,'Open',0,NULL,0,1,1)",
          [date],
        );
        await tx.execute("INSERT INTO ticket_ranges VALUES ('m8',0,1,100000)");
      });
      await db.presentationDefaults.save(
        expectedVersion: 0,
        brightness: 75,
        audio: 0,
        options: const PresentationOptions(
          sound: false,
          bluetoothReminder: false,
        ),
      );
      await db.mediaDefaults.replaceEventDefaults(const [
        DefaultEventMedia(
          role: 'background',
          position: 0,
          bundledKey: 'ruffle.winter.v1.evening',
        ),
      ], expectedVersion: 0);
      final run = await db.enterPlay(
        (await db.playCatalog.lookup('m8'))!,
        newRequestId(),
      );
      session = (await db.presentationSnapshots.read(run.id))!.sessionId!;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            applicationDatabaseProvider.overrideWith((ref) async => db),
          ],
          child: MaterialApp(home: PresentationScreen(runId: run.id)),
        ),
      );
      await waitFor(find.text('Spin'));
      await waitForNative();
      final panel = find.ancestor(
        of: find.text('Spin'),
        matching: find.byType(Card),
      );
      expect(tester.widget<Card>(panel).color, Colors.transparent);
      final backgroundBounds = tester.getRect(find.byType(MediaSurface));
      final panelBounds = tester.getRect(panel);
      expect(
        backgroundBounds.bottom - panelBounds.bottom,
        inInclusiveRange(20, 40),
      );
      smoke['transparentBottomPanel'] = true;
      await tester.tap(find.text('Spin'));
      await waitFor(find.text('Acknowledge result'));
      final committed = (await db.presentationSnapshots.read(run.id))!;
      await tester.pump(const Duration(seconds: 1));
      expect(views(await snapshot()).single['active'], false);
      await tester.tap(find.text('Acknowledge result'));
      await waitFor(find.text('Spin'));
      await tester.pump(const Duration(seconds: 1));
      expect(views(await snapshot()).single['active'], true);
      smoke['committedDraw'] = {
        'count': committed.drawCount,
        'hasSavedResult': committed.pendingDrawId != null,
      };
      event('capture', {'name': 'presentation'});
      await tester.pump(const Duration(seconds: 5));
      SchedulerBinding.instance.addTimingsCallback(timings);
      final samples = <Map<String, dynamic>>[];
      final clock = Stopwatch()..start();
      final initial = await snapshot();
      event('start', {'seconds': seconds, 'snapshot': initial});
      var nextSample = 10;
      while (clock.elapsed.inSeconds < seconds) {
        await tester.pump(const Duration(seconds: 1));
        if (clock.elapsed.inSeconds >= nextSample) {
          final sample = {
            'seconds': clock.elapsedMilliseconds / 1000,
            ...await snapshot(),
          };
          samples.add(sample);
          event('sample', sample);
          nextSample += 10;
        }
      }
      final finalSnapshot = await snapshot();
      final saved = (await db.presentationSnapshots.read(run.id))!;
      expect(saved.drawCount, committed.drawCount);
      expect(saved.pendingDrawId, isNull);
      expect(views(finalSnapshot).single['active'], true);
      final report = <String, dynamic>{
        'smoke': smoke,
        'before': initial,
        'after': finalSnapshot,
        'seconds': clock.elapsedMilliseconds / 1000,
        'samples': samples,
        'flutterFrames': totalFrames,
        'flutterFramesOver16667us': slowFrames,
        'frameTimingScope':
            'Flutter pipeline only; native compositor deadlines excluded',
      };
      double p95(Iterable<int> source) {
        final list = source.toList()..sort();
        return list.isEmpty
            ? 0
            : list[((list.length - 1) * .95).floor()] / 1000;
      }

      report['buildP95ms'] = p95(
        frames.map((f) => f.buildDuration.inMicroseconds),
      );
      report['rasterP95ms'] = p95(
        frames.map((f) => f.rasterDuration.inMicroseconds),
      );
      report['timingsWindowFrames'] = frames.length;
      if (const bool.fromEnvironment('RUFFLE_M8_LIBRARY') ||
          const bool.fromEnvironment('RUFFLE_M8_PAIRED_SPLIT')) {
        const paired = bool.fromEnvironment('RUFFLE_M8_PAIRED_SPLIT');
        // Samsung may retain freeform mode for this task, so do this after
        // fullscreen orientation checks and the separate live-driver interval.
        event(paired ? 'pairedSplitReady' : 'multiWindow');
        var observed = false;
        for (var i = 0; i < (paired ? 6000 : 80); i++) {
          await tester.pump(const Duration(milliseconds: 100));
          final layout = await snapshot();
          if (layout['inMultiWindow'] == true &&
              views(layout).length == 1 &&
              views(layout).single['active'] == true) {
            observed = true;
            break;
          }
        }
        expect(observed, isTrue);
        expect(tester.takeException(), isNull);
        final resizedBefore = await snapshot();
        await tester.pump(const Duration(seconds: 2));
        final resizedAfter = await snapshot();
        expect(views(resizedAfter).single['active'], true);
        expect(
          views(resizedAfter).single['draws'],
          greaterThan(views(resizedBefore).single['draws']),
        );
        await tester.tap(find.text('Spin'));
        await waitFor(find.text('Acknowledge result'));
        await tester.pump(const Duration(seconds: 1));
        expect(views(await snapshot()).single['active'], false);
        await tester.tap(find.text('Acknowledge result'));
        await waitFor(find.text('Spin'));
        await tester.pump(const Duration(seconds: 1));
        expect(views(await snapshot()).single['active'], true);
        smoke[paired ? 'realAndroidPairedSplit' : 'realAndroidMultiWindow'] = {
          'observed': observed,
          'kind': paired
              ? 'Attended pair; confirm task mode in host receipt'
              : 'Samsung freeform mode 5; not a paired split-screen test',
          'nativeDrawsAndRevealAcknowledgePassed': true,
          'logicalWidth':
              tester.view.physicalSize.width / tester.view.devicePixelRatio,
          'logicalHeight':
              tester.view.physicalSize.height / tester.view.devicePixelRatio,
        };
        if (paired) {
          event(
            'pairedSplitObserved',
            smoke['realAndroidPairedSplit'] as Map<String, dynamic>,
          );
        }
      }
      binding.reportData = report;
      event('complete', {
        'seconds': clock.elapsedMilliseconds / 1000,
        'snapshot': finalSnapshot,
      });
    } finally {
      SchedulerBinding.instance.removeTimingsCallback(timings);
      await tester.pumpWidget(const SizedBox());
      if (session != null) await db.presentation.stop(session);
      await control.invokeMethod<void>('orientation', 'restore');
      await db.close();
      admin.dispose();
      await directory.delete(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 45)));
}
