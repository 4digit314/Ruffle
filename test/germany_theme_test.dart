import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/germany_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/germany_artwork.dart';
import 'package:ruffle/features/media/presentation/germany_scene.dart';

import '../tool/germany_review.dart';

void main() {
  test(
    'eight immutable original sets validate without production registration',
    () {
      expect(GermanyPreset.values.length, 8);
      expect(germanyContent.values.map((p) => p.key).toSet().length, 8);
      expect(() => germanyContent.clear(), throwsUnsupportedError);
      for (final preset in GermanyPreset.values) {
        final p = germanyContent[preset]!;
        expect(p.validate(), isEmpty);
        expect(p.renderers.nativeEffectLayers, 0);
        expect(p.particles, 0);
        expect(p.snowAllowed, isFalse);
        expect(BundledMedia.lookup(p.key), isNotNull);
        expect(p.timelines[SceneRole.ambient]!.seconds, 60);
        expect(p.timelines[SceneRole.intro]!.seconds, 6);
        expect(p.timelines[SceneRole.celebration]!.seconds, 3);
        expect(p.timelines[SceneRole.poster]!.seconds, 0);
        final anchors = p.geometry.anchors;
        expect(
          anchors.containsKey(SceneAnchor.vehicle),
          preset == GermanyPreset.montage || preset == GermanyPreset.berlin,
        );
        expect(anchors.containsKey(SceneAnchor.doorway), false);
        expect(anchors.containsKey(SceneAnchor.partner), true);
      }
      for (final winter in WinterPreset.values) {
        expect(BundledMedia.isBackground(winter.key), isTrue);
      }
    },
  );
  test('every German preset resolves its redistribution manifest', () {
    for (final preset in germanyContent.values) {
      final file = File(preset.provenance);
      expect(
        file.existsSync(),
        isTrue,
        reason: '${preset.key} must resolve its provenance file',
      );
      final manifest =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      expect(manifest['workItem'], 'RUFFLE-ME-M8-10');
      expect(manifest['milestone'], 'RUFLE-M8');
      expect(manifest['sources'], isNotEmpty);
      expect(manifest['exports'], isNotEmpty);
    }
  });
  test(
    'seven montage cards have bounded dissolves and repeat across eight hours',
    () {
      for (var i = 0; i < germanyLeaves.length; i++) {
        final start = germanyCardStarts[i], end = germanyCardStarts[i + 1];
        expect(
          germanyMoment(GermanyPreset.montage, start).scene,
          germanyLeaves[i],
        );
        final dissolve = germanyMoment(GermanyPreset.montage, end - .5);
        expect(dissolve.blend, .5);
        expect(dissolve.next, germanyLeaves[(i + 1) % 7]);
      }
      for (var frame = 0; frame < 1800; frame++) {
        final t = frame / 30;
        final now = germanyMoment(GermanyPreset.montage, t);
        final later = germanyMoment(GermanyPreset.montage, t + 28800);
        expect(later.scene, now.scene);
        expect(later.seconds, closeTo(now.seconds, 1e-9));
        expect(later.blend, closeTo(now.blend, 1e-9));
      }
      expect(
        () => germanyMoment(GermanyPreset.bonn, double.infinity),
        throwsArgumentError,
      );
      expect(
        () => germanyMoment(GermanyPreset.festival, -1),
        throwsArgumentError,
      );
    },
  );
  test(
    'approved host presents gifts and stays visible on the rail platform',
    () {
      for (final preset in GermanyPreset.values) {
        for (var frame = 0; frame < 1800; frame++) {
          final pose = germanyPose(preset, SceneRole.ambient, frame / 30);
          expect(pose.opacity, 1);
        }
        expect(
          germanyPose(preset, SceneRole.celebration, 1.5).holdingGift,
          isTrue,
        );
        expect(germanyPose(preset, SceneRole.poster, 40).holdingGift, isFalse);
      }
      expect(
        germanyHostShift(
          GermanyPreset.cologne,
          SceneRole.ambient,
          8,
          const Size(1050, 1050),
        ).dx,
        lessThan(-36),
      );
      expect(
        germanyHostShift(
          GermanyPreset.cologne,
          SceneRole.ambient,
          12,
          const Size(1050, 1050),
        ),
        Offset.zero,
      );
      expect(
        germanyHostShift(
          GermanyPreset.montage,
          SceneRole.ambient,
          8,
          const Size(1050, 1050),
        ),
        Offset.zero,
      );
    },
  );
  test(
    'Berlin train stays bounded and wraps entirely outside the viewport',
    () {
      expect(germanyTrainX(0), -.45);
      expect(germanyTrainX(30), closeTo(.5, 1e-10));
      expect(germanyTrainX(59.999999), closeTo(1.45, 1e-7));
      expect(germanyTrainX(60), -.45);
      expect(germanyTrainX(28818), germanyTrainX(18));
      expect(() => germanyTrainX(double.nan), throwsArgumentError);
    },
  );
  testWidgets(
    'Berlin train is visible mid-journey and has a continuous rendered loop seam',
    (tester) async {
      await tester.runAsync(() async {
        final art = GermanyArtwork();
        await art.prepare();
        Future<List<int>> pixels(double seconds) async {
          final recorder = ui.PictureRecorder();
          art.paint(
            Canvas(recorder),
            const Size(640, 400),
            GermanyPreset.berlin,
            SceneRole.ambient,
            seconds,
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(640, 400);
          try {
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            return data.buffer
                .asUint8List(data.offsetInBytes, data.lengthInBytes)
                .toList();
          } finally {
            image.dispose();
            picture.dispose();
          }
        }

        try {
          final end = await pixels(59.999999);
          final start = await pixels(0);
          var changed = 0;
          // Whole foreground covers the entire Berlin train route.
          for (var y = 260; y < 370; y++) {
            for (var x = 0; x < 640; x++) {
              final i = (y * 640 + x) * 4;
              if ((end[i] - start[i]).abs() > 3 ||
                  (end[i + 1] - start[i + 1]).abs() > 3 ||
                  (end[i + 2] - start[i + 2]).abs() > 3) {
                changed++;
              }
            }
          }
          expect(
            changed,
            lessThan(20),
            reason: 'Berlin train must not pop into view at wrap',
          );
          final middle = await pixels(30);
          var trainPixels = 0;
          for (var y = 280; y < 350; y++) {
            for (var x = 180; x < 355; x++) {
              final i = (y * 640 + x) * 4;
              if ((middle[i] - start[i]).abs() > 3 ||
                  (middle[i + 1] - start[i + 1]).abs() > 3 ||
                  (middle[i + 2] - start[i + 2]).abs() > 3) {
                trainPixels++;
              }
            }
          }
          expect(
            trainPixels,
            greaterThan(300),
            reason: 'train must be rendered inside the sampled route',
          );
        } finally {
          art.dispose();
        }
      });
    },
  );
  testWidgets(
    'observation deck supports the host in landscape portrait and split screen',
    (tester) async {
      await tester.runAsync(() async {
        final art = GermanyArtwork();
        await art.prepare();
        try {
          for (final size in [
            const Size(640, 400),
            const Size(400, 640),
            const Size(320, 400),
          ]) {
            final rec = ui.PictureRecorder();
            art.paint(
              Canvas(rec),
              size,
              GermanyPreset.montage,
              SceneRole.poster,
              0,
            );
            final picture = rec.endRecording();
            final image = await picture.toImage(
              size.width.toInt(),
              size.height.toInt(),
            );
            try {
              final pixels = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!;
              // Beside the right boot, just below the approved rig-v1 sole.
              // This must be carriage decking, rather than sky/paper under a floating host.
              final scale = size.shortestSide / 1050;
              final x = (size.width * .80 + 30 * scale).round(),
                  y = (size.height * .78 + 92 * scale).round();
              final index = (y * size.width.toInt() + x) * 4;
              expect(pixels.getUint8(index), closeTo(175, 4));
              expect(pixels.getUint8(index + 1), closeTo(121, 4));
              expect(pixels.getUint8(index + 2), closeTo(95, 4));
            } finally {
              image.dispose();
              picture.dispose();
            }
          }
        } finally {
          art.dispose();
        }
      });
    },
  );
  testWidgets('full rail montage has a continuous rendered loop seam', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final art = GermanyArtwork();
      await art.prepare();
      Future<List<int>> pixels(double seconds) async {
        final rec = ui.PictureRecorder();
        art.paint(
          Canvas(rec),
          const Size(640, 400),
          GermanyPreset.montage,
          SceneRole.ambient,
          seconds,
          timeOfDay: GermanyTimeOfDay.earlyEvening,
        );
        final picture = rec.endRecording();
        final image = await picture.toImage(640, 400);
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          return data.buffer
              .asUint8List(data.offsetInBytes, data.lengthInBytes)
              .toList();
        } finally {
          image.dispose();
          picture.dispose();
        }
      }

      try {
        final first = await pixels(0), last = await pixels(59.999999);
        var changed = 0;
        for (var i = 0; i < first.length; i += 4) {
          expect(first[i + 3], 255);
          expect(last[i + 3], 255);
          if ((first[i] - last[i]).abs() > 3 ||
              (first[i + 1] - last[i + 1]).abs() > 3 ||
              (first[i + 2] - last[i + 2]).abs() > 3) {
            changed++;
          }
        }
        expect(
          changed,
          lessThan(80),
          reason: 'landmark dissolve, carriage and approved host must all meet at wrap',
        );
      } finally {
        art.dispose();
      }
    });
  });
  testWidgets(
    'bounded pictures survive montage frames and resize then dispose',
    (tester) async {
      await tester.runAsync(() async {
        final art = GermanyArtwork();
        await art.prepare();
        expect(art.host.imageCount, 21);
        expect(art.host.decodedBytes, lessThan(4 * 1024 * 1024));
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (var i = 0; i < 60; i++) {
          art.paint(
            canvas,
            const Size(640, 400),
            GermanyPreset.montage,
            SceneRole.ambient,
            i.toDouble(),
          );
          expect(art.pictureCount, 8);
          expect(art.sceneryBuilds, 7);
        }
        art.paint(
          canvas,
          const Size(400, 640),
          GermanyPreset.bonn,
          SceneRole.poster,
          0,
        );
        expect(art.pictureCount, 8);
        expect(art.sceneryBuilds, 14);
        recorder.endRecording().dispose();
        art.dispose();
        art.dispose();
        expect(art.pictureCount, 0);
        expect(art.host.imageCount, 0);
      });
    },
  );
  testWidgets(
    'lighting variants darken the sky and replace rather than grow the cache',
    (tester) async {
      await tester.runAsync(() async {
        final art = GermanyArtwork();
        await art.prepare();
        Future<List<int>> pixels(
          GermanyPreset preset,
          GermanyTimeOfDay light,
        ) async {
          final recorder = ui.PictureRecorder();
          art.paint(
            Canvas(recorder),
            const Size(320, 200),
            preset,
            SceneRole.poster,
            0,
            timeOfDay: light,
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(320, 200);
          try {
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            return data.buffer
                .asUint8List(data.offsetInBytes, data.lengthInBytes)
                .toList();
          } finally {
            image.dispose();
            picture.dispose();
          }
        }

        try {
          for (final preset in GermanyPreset.values) {
            final first = await pixels(preset, GermanyTimeOfDay.daylight);
            var previous = 1000;
            for (final light in GermanyTimeOfDay.values) {
              final data = await pixels(preset, light);
              expect(art.pictureCount, 8);
              expect(art.approximatePictureBytes, lessThan(512 * 1024));
              // Top-right unobstructed sky avoids moon, stars, lamps and host.
              if (preset != GermanyPreset.montage) {
                final index = (10 * 320 + 305) * 4;
                final brightness =
                    data[index] + data[index + 1] + data[index + 2];
                expect(brightness, lessThan(previous));
                previous = brightness;
              }
              expect(data[3], 255);
              expect(data.last, 255);
            }
            expect(await pixels(preset, GermanyTimeOfDay.daylight), first);
          }
        } finally {
          art.dispose();
        }
        expect(art.pictureCount, 0);
      });
    },
  );
  testWidgets(
    'lighting changes stay frozen during reveal then apply with the queued scene',
    (tester) async {
      Future<void> scene(
        GermanyTimeOfDay light, {
        bool revealing = false,
        bool reduced = false,
      }) => tester.pumpWidget(
        MaterialApp(
          home: GermanyScene(
            timeOfDay: light,
            revealing: revealing,
            reducedMotion: reduced,
          ),
        ),
      );
      GermanyFramePainter painter() =>
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is GermanyFramePainter,
                    ),
                  )
                  .painter!
              as GermanyFramePainter;
      await scene(GermanyTimeOfDay.daylight);
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await scene(GermanyTimeOfDay.sunset, revealing: true);
      expect(painter().timeOfDay, GermanyTimeOfDay.daylight);
      await scene(GermanyTimeOfDay.sunset);
      expect(painter().timeOfDay, GermanyTimeOfDay.daylight);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().timeOfDay, GermanyTimeOfDay.sunset);
      await scene(GermanyTimeOfDay.lateEvening, revealing: true, reduced: true);
      expect(painter().timeOfDay, GermanyTimeOfDay.sunset);
      await scene(GermanyTimeOfDay.lateEvening, reduced: true);
      expect(painter().timeOfDay, GermanyTimeOfDay.lateEvening);
      expect(painter().role, SceneRole.poster);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('disposing pending host preparation frees all owned resources', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final art = GermanyArtwork();
      final pending = art.prepare();
      art.dispose();
      await pending;
      expect(art.host.imageCount, 0);
      expect(art.host.pictureCount, 0);
      expect(art.pictureCount, 0);
    });
  });
  testWidgets(
    'pause, reveal, lifecycle, ticker and reduced motion freeze the content',
    (tester) async {
      Future<void> scene({
        bool paused = false,
        bool revealing = false,
        bool reduced = false,
        bool ticker = true,
      }) => tester.pumpWidget(
        MaterialApp(
          home: TickerMode(
            enabled: ticker,
            child: GermanyScene(
              paused: paused,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        ),
      );
      GermanyFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is GermanyFramePainter,
                    ),
                  )
                  .painter!
              as GermanyFramePainter);
      await scene();
      await tester.pump(const Duration(seconds: 2));
      expect(painter().time.frame, greaterThan(0));
      await scene(paused: true);
      final frame = painter().time.frame;
      await tester.pump(const Duration(seconds: 3));
      expect(painter().time.frame, frame);
      await scene(revealing: true);
      await tester.pump(const Duration(seconds: 2));
      expect(painter().time.frame, frame);
      await scene();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      final inactive = painter().time.frame;
      await tester.pump(const Duration(seconds: 2));
      expect(painter().time.frame, inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await scene(ticker: false);
      final disabled = painter().time.frame;
      await tester.pump(const Duration(seconds: 2));
      expect(painter().time.frame, disabled);
      await scene(reduced: true);
      expect(painter().role, SceneRole.poster);
      expect(painter().seconds, 0);
      expect(find.text('Skip intro'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'celebration preserves the ambient story time instead of restarting the montage',
    (tester) async {
      Future<void> scene(int celebration) => tester.pumpWidget(
        MaterialApp(
          home: GermanyScene(
            preset: GermanyPreset.montage,
            celebration: celebration,
          ),
        ),
      );
      GermanyFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is GermanyFramePainter,
                    ),
                  )
                  .painter!
              as GermanyFramePainter);
      await scene(0);
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 28));
      final before = painter().ambientSeconds;
      await scene(1);
      expect(painter().role, SceneRole.celebration);
      expect(painter().seconds, 0);
      expect(painter().ambientSeconds, before);
      expect(
        germanyMoment(painter().preset, painter().ambientSeconds).scene,
        GermanyPreset.cologne,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(painter().seconds, closeTo(1, .05));
      expect(painter().ambientSeconds, greaterThan(before));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('queued preset applies after reveal without a moving clock', (
    tester,
  ) async {
    Future<void> scene({required bool revealing, required bool reduced}) =>
        tester.pumpWidget(
          MaterialApp(
            home: GermanyScene(
              preset: revealing || reduced
                  ? GermanyPreset.stuttgart
                  : GermanyPreset.cologne,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        );
    GermanyFramePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is GermanyFramePainter,
                  ),
                )
                .painter!
            as GermanyFramePainter;
    await scene(revealing: false, reduced: false);
    await scene(revealing: true, reduced: true);
    expect(painter().preset, GermanyPreset.cologne);
    await scene(revealing: false, reduced: true);
    expect(painter().preset, GermanyPreset.stuttgart);
    expect(painter().role, SceneRole.poster);
    expect(painter().time.isAnimating, isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
  testWidgets('review controls fit a narrow viewport at 200 percent text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: const GermanyReview(),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Pause'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('host preparation failure switches to a stable static poster', (
    tester,
  ) async {
    Future<void> scene(int celebration) => tester.pumpWidget(
      MaterialApp(home: GermanyScene(celebration: celebration)),
    );
    GermanyFramePainter painter() =>
        (tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is GermanyFramePainter,
                  ),
                )
                .painter!
            as GermanyFramePainter);
    await scene(0);
    painter().artwork.host.cacheFailed = true;
    await scene(1);
    expect(painter().role, SceneRole.poster);
    expect(painter().time.isAnimating, isFalse);
    expect(painter().ambientSeconds, 0);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'intro skip, frozen celebration and deferred reveal preset switch',
    (tester) async {
      Future<void> scene({
        GermanyPreset preset = GermanyPreset.cologne,
        bool revealing = false,
        int celebration = 0,
      }) => tester.pumpWidget(
        MaterialApp(
          home: GermanyScene(
            preset: preset,
            revealing: revealing,
            celebration: celebration,
          ),
        ),
      );
      GermanyFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is GermanyFramePainter,
                    ),
                  )
                  .painter!
              as GermanyFramePainter);
      await scene();
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      expect(find.text('Skip intro'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await scene(
        preset: GermanyPreset.stuttgart,
        revealing: true,
        celebration: 1,
      );
      expect(painter().preset, GermanyPreset.cologne);
      final progress = painter().time.celebrationProgress;
      await tester.pump(const Duration(seconds: 8));
      expect(painter().time.celebrationProgress, progress);
      await scene(preset: GermanyPreset.stuttgart, celebration: 1);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().preset, GermanyPreset.stuttgart);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
