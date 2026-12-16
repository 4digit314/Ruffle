import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/britain_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/britain_artwork.dart';
import 'package:ruffle/features/media/presentation/britain_scene.dart';

import '../tool/britain_review.dart';

void main() {
  test(
    'seven immutable original sets validate without production registration',
    () {
      expect(BritainPreset.values.length, 7);
      expect(britainContent.values.map((p) => p.key).toSet().length, 7);
      expect(() => britainContent.clear(), throwsUnsupportedError);
      for (final preset in BritainPreset.values) {
        final p = britainContent[preset]!;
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
          preset == BritainPreset.stately,
        );
        expect(
          anchors.containsKey(SceneAnchor.doorway),
          preset == BritainPreset.stately,
        );
        expect(
          anchors.containsKey(SceneAnchor.partner),
          preset != BritainPreset.montage,
        );
      }
      for (final winter in WinterPreset.values) {
        expect(BundledMedia.isBackground(winter.key), isTrue);
      }
    },
  );
  test(
    'six separate montage postcards and dissolves repeat across eight hours',
    () {
      for (var i = 0; i < britainLeaves.length; i++) {
        expect(
          britainMoment(BritainPreset.montage, i * 10).scene,
          britainLeaves[i],
        );
        expect(britainMoment(BritainPreset.montage, i * 10 + 9.5).blend, .5);
        expect(
          britainMoment(BritainPreset.montage, i * 10 + 9.5).next,
          britainLeaves[(i + 1) % 6],
        );
      }
      for (var frame = 0; frame < 1800; frame++) {
        final t = frame / 30;
        final now = britainMoment(BritainPreset.montage, t);
        final later = britainMoment(BritainPreset.montage, t + 28800);
        expect(later.scene, now.scene);
        expect(later.seconds, closeTo(now.seconds, 1e-10));
        expect(later.blend, closeTo(now.blend, 1e-10));
      }
      expect(
        () => britainMoment(BritainPreset.wales, double.infinity),
        throwsArgumentError,
      );
      expect(
        () => britainMoment(BritainPreset.edinburgh, -1),
        throwsArgumentError,
      );
    },
  );
  test('stately house entry/exit has continuous hidden intervals and visible posters', () {
    for (final t in [10.0, 12.0, 34.0, 36.0]) {
      expect(
        britainPose(BritainPreset.stately, SceneRole.ambient, t).opacity,
        0,
      );
    }
    for (final t in [0.0, 18.0, 42.0, 59.99]) {
      expect(
        britainPose(BritainPreset.stately, SceneRole.ambient, t).opacity,
        1,
      );
    }
    for (final t in [14.0, 15.0, 17.99, 38.0, 39.0, 41.99]) {
      final pose = britainPose(BritainPreset.stately, SceneRole.ambient, t);
      final reflected =
          pose.x +
          britainHostShift(BritainPreset.stately, SceneRole.ambient, t);
      expect(reflected, closeTo(-pose.x, 1e-10));
    }
    for (final role in [
      SceneRole.poster,
      SceneRole.intro,
      SceneRole.celebration,
    ]) {
      expect(britainPose(BritainPreset.stately, role, 0).opacity, 1);
    }
  });
  testWidgets('stately car returns continuously before the ambient loop seam', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final art = BritainArtwork();
      await art.prepare();
      Future<List<int>> pixels(double seconds) async {
        final recorder = ui.PictureRecorder();
        art.paint(
          Canvas(recorder),
          const Size(640, 400),
          BritainPreset.stately,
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
        // Foreground car region only; clouds, train and host have separate loops.
        for (var y = 298; y < 344; y++) {
          for (var x = 490; x < 615; x++) {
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
          reason: 'car must not pop into view at wrap',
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
        final art = BritainArtwork();
        await art.prepare();
        expect(art.host.imageCount, 21);
        expect(art.host.decodedBytes, lessThan(4 * 1024 * 1024));
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (var i = 0; i < 60; i++) {
          art.paint(
            canvas,
            const Size(640, 400),
            BritainPreset.montage,
            SceneRole.ambient,
            i.toDouble(),
          );
          expect(art.pictureCount, 9);
          expect(art.sceneryBuilds, 6);
        }
        art.paint(
          canvas,
          const Size(400, 640),
          BritainPreset.wales,
          SceneRole.poster,
          0,
        );
        expect(art.pictureCount, 9);
        expect(art.sceneryBuilds, 12);
        recorder.endRecording().dispose();
        art.dispose();
        art.dispose();
        expect(art.pictureCount, 0);
        expect(art.host.imageCount, 0);
      });
    },
  );
  testWidgets('disposing pending host preparation frees all owned resources', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final art = BritainArtwork();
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
            child: BritainScene(
              paused: paused,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        ),
      );
      BritainFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is BritainFramePainter,
                    ),
                  )
                  .painter!
              as BritainFramePainter);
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
          home: BritainScene(
            preset: BritainPreset.montage,
            celebration: celebration,
          ),
        ),
      );
      BritainFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is BritainFramePainter,
                    ),
                  )
                  .painter!
              as BritainFramePainter);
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
        britainMoment(painter().preset, painter().ambientSeconds).scene,
        BritainPreset.towerBridge,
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
            home: BritainScene(
              preset: revealing || reduced
                  ? BritainPreset.towerBridge
                  : BritainPreset.westminster,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        );
    BritainFramePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is BritainFramePainter,
                  ),
                )
                .painter!
            as BritainFramePainter;
    await scene(revealing: false, reduced: false);
    await scene(revealing: true, reduced: true);
    expect(painter().preset, BritainPreset.westminster);
    await scene(revealing: false, reduced: true);
    expect(painter().preset, BritainPreset.towerBridge);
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
        home: const BritainReview(),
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
      MaterialApp(home: BritainScene(celebration: celebration)),
    );
    BritainFramePainter painter() =>
        (tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is BritainFramePainter,
                  ),
                )
                .painter!
            as BritainFramePainter);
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
        BritainPreset preset = BritainPreset.westminster,
        bool revealing = false,
        int celebration = 0,
      }) => tester.pumpWidget(
        MaterialApp(
          home: BritainScene(
            preset: preset,
            revealing: revealing,
            celebration: celebration,
          ),
        ),
      );
      BritainFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is BritainFramePainter,
                    ),
                  )
                  .painter!
              as BritainFramePainter);
      await scene();
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      expect(find.text('Skip intro'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await scene(
        preset: BritainPreset.towerBridge,
        revealing: true,
        celebration: 1,
      );
      expect(painter().preset, BritainPreset.westminster);
      final progress = painter().time.celebrationProgress;
      await tester.pump(const Duration(seconds: 8));
      expect(painter().time.celebrationProgress, progress);
      await scene(preset: BritainPreset.towerBridge, celebration: 1);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().preset, BritainPreset.towerBridge);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
