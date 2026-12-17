import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/estonia_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/estonia_artwork.dart';
import 'package:ruffle/features/media/presentation/estonia_scene.dart';

import '../tool/estonia_review.dart';

void main() {
  test(
    'eight immutable original sets validate without production registration',
    () {
      expect(EstoniaPreset.values.length, 8);
      expect(estoniaContent.values.map((p) => p.key).toSet().length, 8);
      expect(() => estoniaContent.clear(), throwsUnsupportedError);
      for (final preset in EstoniaPreset.values) {
        final p = estoniaContent[preset]!;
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
          preset == EstoniaPreset.saaremaa,
        );
        expect(anchors.containsKey(SceneAnchor.doorway), false);
        expect(
          anchors.containsKey(SceneAnchor.partner),
          preset != EstoniaPreset.montage,
        );
      }
      for (final winter in WinterPreset.values) {
        expect(BundledMedia.isBackground(winter.key), isTrue);
      }
    },
  );
  test(
    'seven montage cards have bounded dissolves and repeat across eight hours',
    () {
      for (var i = 0; i < estoniaLeaves.length; i++) {
        final start = estoniaCardStarts[i], end = estoniaCardStarts[i + 1];
        expect(
          estoniaMoment(EstoniaPreset.montage, start).scene,
          estoniaLeaves[i],
        );
        final dissolve = estoniaMoment(EstoniaPreset.montage, end - .5);
        expect(dissolve.blend, .5);
        expect(dissolve.next, estoniaLeaves[(i + 1) % 7]);
      }
      for (var frame = 0; frame < 1800; frame++) {
        final t = frame / 30;
        final now = estoniaMoment(EstoniaPreset.montage, t);
        final later = estoniaMoment(EstoniaPreset.montage, t + 28800);
        expect(later.scene, now.scene);
        expect(later.seconds, closeTo(now.seconds, 1e-9));
        expect(later.blend, closeTo(now.blend, 1e-9));
      }
      expect(
        () => estoniaMoment(EstoniaPreset.kihnu, double.infinity),
        throwsArgumentError,
      );
      expect(
        () => estoniaMoment(EstoniaPreset.setomaa, -1),
        throwsArgumentError,
      );
    },
  );
  test(
    'boarding hides the host during crossing and exits on the same side',
    () {
      for (final t in [12.0, 18.0, 23.999, 24.0]) {
        expect(
          estoniaPose(EstoniaPreset.saaremaa, SceneRole.ambient, t).opacity,
          0,
        );
      }
      for (final t in [0.0, 28.0, 59.99]) {
        expect(
          estoniaPose(EstoniaPreset.saaremaa, SceneRole.ambient, t).opacity,
          1,
        );
      }
      const size = Size(1050, 1050);
      for (final t in [24.0, 25.0, 27.99]) {
        final pose = estoniaPose(EstoniaPreset.saaremaa, SceneRole.ambient, t);
        final shift = estoniaHostShift(
          EstoniaPreset.saaremaa,
          SceneRole.ambient,
          t,
          size,
        );
        expect(pose.x + shift.dx, closeTo(-pose.x, 1e-10));
      }
      expect(
        estoniaPose(EstoniaPreset.saaremaa, SceneRole.poster, 18).opacity,
        1,
      );
      expect(
        estoniaHostShift(EstoniaPreset.oldTown, SceneRole.ambient, 8, size).dx,
        lessThan(-60),
      );
      expect(
        estoniaHostShift(EstoniaPreset.oldTown, SceneRole.ambient, 12, size),
        Offset.zero,
      );
    },
  );
  test(
    'ferry parks for boarding, crosses, departs and returns before wrap',
    () {
      expect(estoniaFerryX(8), .86);
      expect(estoniaFerryX(18), closeTo(.38, 1e-10));
      expect(estoniaFerryX(28), .86);
      expect(estoniaFerryX(37), greaterThan(1));
      expect(estoniaFerryX(48), isNull);
      expect(estoniaFerryX(59.999999), closeTo(estoniaFerryX(0)!, 1e-10));
      expect(estoniaFerryX(28818), estoniaFerryX(18));
      expect(() => estoniaFerryX(double.nan), throwsArgumentError);
    },
  );
  testWidgets(
    'Saaremaa ferry returns continuously before the ambient loop seam',
    (tester) async {
      await tester.runAsync(() async {
        final art = EstoniaArtwork();
        await art.prepare();
        Future<List<int>> pixels(double seconds) async {
          final recorder = ui.PictureRecorder();
          art.paint(
            Canvas(recorder),
            const Size(640, 400),
            EstoniaPreset.saaremaa,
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
          // Foreground ferry region; clouds and host have separate loops.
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
            reason: 'ferry must not pop into view at wrap',
          );
        } finally {
          art.dispose();
        }
      });
    },
  );
  testWidgets(
    'bounded pictures survive montage frames and resize then dispose',
    (tester) async {
      await tester.runAsync(() async {
        final art = EstoniaArtwork();
        await art.prepare();
        expect(art.host.imageCount, 21);
        expect(art.host.decodedBytes, lessThan(4 * 1024 * 1024));
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (var i = 0; i < 60; i++) {
          art.paint(
            canvas,
            const Size(640, 400),
            EstoniaPreset.montage,
            SceneRole.ambient,
            i.toDouble(),
          );
          expect(art.pictureCount, 9);
          expect(art.sceneryBuilds, 7);
        }
        art.paint(
          canvas,
          const Size(400, 640),
          EstoniaPreset.kihnu,
          SceneRole.poster,
          0,
        );
        expect(art.pictureCount, 9);
        expect(art.sceneryBuilds, 14);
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
      final art = EstoniaArtwork();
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
            child: EstoniaScene(
              paused: paused,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        ),
      );
      EstoniaFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is EstoniaFramePainter,
                    ),
                  )
                  .painter!
              as EstoniaFramePainter);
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
          home: EstoniaScene(
            preset: EstoniaPreset.montage,
            celebration: celebration,
          ),
        ),
      );
      EstoniaFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is EstoniaFramePainter,
                    ),
                  )
                  .painter!
              as EstoniaFramePainter);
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
        estoniaMoment(painter().preset, painter().ambientSeconds).scene,
        EstoniaPreset.saaremaa,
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
            home: EstoniaScene(
              preset: revealing || reduced
                  ? EstoniaPreset.tvTower
                  : EstoniaPreset.oldTown,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        );
    EstoniaFramePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is EstoniaFramePainter,
                  ),
                )
                .painter!
            as EstoniaFramePainter;
    await scene(revealing: false, reduced: false);
    await scene(revealing: true, reduced: true);
    expect(painter().preset, EstoniaPreset.oldTown);
    await scene(revealing: false, reduced: true);
    expect(painter().preset, EstoniaPreset.tvTower);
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
        home: const EstoniaReview(),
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
      MaterialApp(home: EstoniaScene(celebration: celebration)),
    );
    EstoniaFramePainter painter() =>
        (tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is EstoniaFramePainter,
                  ),
                )
                .painter!
            as EstoniaFramePainter);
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
        EstoniaPreset preset = EstoniaPreset.oldTown,
        bool revealing = false,
        int celebration = 0,
      }) => tester.pumpWidget(
        MaterialApp(
          home: EstoniaScene(
            preset: preset,
            revealing: revealing,
            celebration: celebration,
          ),
        ),
      );
      EstoniaFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is EstoniaFramePainter,
                    ),
                  )
                  .painter!
              as EstoniaFramePainter);
      await scene();
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      expect(find.text('Skip intro'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await scene(
        preset: EstoniaPreset.tvTower,
        revealing: true,
        celebration: 1,
      );
      expect(painter().preset, EstoniaPreset.oldTown);
      final progress = painter().time.celebrationProgress;
      await tester.pump(const Duration(seconds: 8));
      expect(painter().time.celebrationProgress, progress);
      await scene(preset: EstoniaPreset.tvTower, celebration: 1);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().preset, EstoniaPreset.tvTower);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
