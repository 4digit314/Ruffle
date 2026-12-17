import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/denmark_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/denmark_artwork.dart';
import 'package:ruffle/features/media/presentation/denmark_scene.dart';

import '../tool/denmark_review.dart';

void main() {
  test(
    'seven immutable original sets validate without production registration',
    () {
      expect(DenmarkPreset.values.length, 7);
      expect(denmarkContent.values.map((p) => p.key).toSet().length, 7);
      expect(() => denmarkContent.clear(), throwsUnsupportedError);
      for (final preset in DenmarkPreset.values) {
        final p = denmarkContent[preset]!;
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
          preset == DenmarkPreset.nyhavn,
        );
        expect(anchors.containsKey(SceneAnchor.doorway), false);
        expect(
          anchors.containsKey(SceneAnchor.partner),
          preset != DenmarkPreset.montage,
        );
      }
      for (final winter in WinterPreset.values) {
        expect(BundledMedia.isBackground(winter.key), isTrue);
      }
    },
  );
  test(
    'six montage cards have bounded dissolves and repeat across eight hours',
    () {
      for (var i = 0; i < denmarkLeaves.length; i++) {
        final start = denmarkCardStarts[i], end = denmarkCardStarts[i + 1];
        expect(
          denmarkMoment(DenmarkPreset.montage, start).scene,
          denmarkLeaves[i],
        );
        final dissolve = denmarkMoment(DenmarkPreset.montage, end - .5);
        expect(dissolve.blend, .5);
        expect(dissolve.next, denmarkLeaves[(i + 1) % 6]);
      }
      for (var frame = 0; frame < 1800; frame++) {
        final t = frame / 30;
        final now = denmarkMoment(DenmarkPreset.montage, t);
        final later = denmarkMoment(DenmarkPreset.montage, t + 28800);
        expect(later.scene, now.scene);
        expect(later.seconds, closeTo(now.seconds, 1e-9));
        expect(later.blend, closeTo(now.blend, 1e-9));
      }
      expect(
        () => denmarkMoment(DenmarkPreset.cycling, double.infinity),
        throwsArgumentError,
      );
      expect(
        () => denmarkMoment(DenmarkPreset.midsummer, -1),
        throwsArgumentError,
      );
    },
  );
  test('boat arrival and departure hide the host with same-side exit', () {
    for (final t in [0.0, 7.999, 46.0, 59.999]) {
      expect(
        denmarkPose(DenmarkPreset.nyhavn, SceneRole.ambient, t).opacity,
        0,
      );
    }
    for (final t in [12.0, 30.0, 42.0]) {
      expect(
        denmarkPose(DenmarkPreset.nyhavn, SceneRole.ambient, t).opacity,
        1,
      );
    }
    const size = Size(1050, 1050);
    for (final t in [8.0, 9.0, 11.99]) {
      final pose = denmarkPose(DenmarkPreset.nyhavn, SceneRole.ambient, t);
      final shift = denmarkHostShift(
        DenmarkPreset.nyhavn,
        SceneRole.ambient,
        t,
        size,
      );
      expect(pose.x + shift.dx, closeTo(-pose.x, 1e-10));
    }
    expect(denmarkPose(DenmarkPreset.nyhavn, SceneRole.poster, 18).opacity, 1);
    expect(
      denmarkHostShift(
        DenmarkPreset.amalienborg,
        SceneRole.ambient,
        8,
        size,
      ).dx,
      lessThan(-60),
    );
    expect(
      denmarkHostShift(DenmarkPreset.amalienborg, SceneRole.ambient, 12, size),
      Offset.zero,
    );
  });
  test(
    'canal boat arrives, parks for exit and boarding, and departs offscreen',
    () {
      expect(denmarkBoatX(0), 1.36);
      expect(denmarkBoatX(8), .86);
      expect(denmarkBoatX(30), .86);
      expect(denmarkBoatX(46), .86);
      expect(denmarkBoatX(54), 1.36);
      expect(denmarkBoatX(59.999999), denmarkBoatX(0));
      expect(denmarkBoatX(28818), denmarkBoatX(18));
      expect(() => denmarkBoatX(double.nan), throwsArgumentError);
      expect(denmarkCycleX(0), -.20);
      expect(denmarkCycleX(59.999999), closeTo(1.20, 1e-7));
      expect(denmarkCycleX(60), -.20);
      expect(denmarkCycleX(30, phase: .5), -.20);
    },
  );
  testWidgets('canal boat and town cyclists wrap outside the viewport', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final art = DenmarkArtwork();
      await art.prepare();
      Future<List<int>> pixels(DenmarkPreset preset, double seconds) async {
        final recorder = ui.PictureRecorder();
        art.paint(
          Canvas(recorder),
          const Size(640, 400),
          preset,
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
        for (final preset in [DenmarkPreset.nyhavn, DenmarkPreset.cycling]) {
          final end = await pixels(preset, 59.999999),
              start = await pixels(preset, 0);
          var changed = 0;
          // Whole foreground covers both cyclists and every boat hull pixel.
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
            reason: '${preset.name} must not pop at wrap',
          );
        }
      } finally {
        art.dispose();
      }
    });
  });
  testWidgets(
    'bounded pictures survive montage frames and resize then dispose',
    (tester) async {
      await tester.runAsync(() async {
        final art = DenmarkArtwork();
        await art.prepare();
        expect(art.host.imageCount, 21);
        expect(art.host.decodedBytes, lessThan(4 * 1024 * 1024));
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (var i = 0; i < 60; i++) {
          art.paint(
            canvas,
            const Size(640, 400),
            DenmarkPreset.montage,
            SceneRole.ambient,
            i.toDouble(),
          );
          expect(art.pictureCount, 8);
          expect(art.sceneryBuilds, 6);
        }
        art.paint(
          canvas,
          const Size(400, 640),
          DenmarkPreset.cycling,
          SceneRole.poster,
          0,
        );
        expect(art.pictureCount, 8);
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
      final art = DenmarkArtwork();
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
            child: DenmarkScene(
              paused: paused,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        ),
      );
      DenmarkFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is DenmarkFramePainter,
                    ),
                  )
                  .painter!
              as DenmarkFramePainter);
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
          home: DenmarkScene(
            preset: DenmarkPreset.montage,
            celebration: celebration,
          ),
        ),
      );
      DenmarkFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is DenmarkFramePainter,
                    ),
                  )
                  .painter!
              as DenmarkFramePainter);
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
        denmarkMoment(painter().preset, painter().ambientSeconds).scene,
        DenmarkPreset.amalienborg,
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
            home: DenmarkScene(
              preset: revealing || reduced
                  ? DenmarkPreset.roundTower
                  : DenmarkPreset.amalienborg,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        );
    DenmarkFramePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is DenmarkFramePainter,
                  ),
                )
                .painter!
            as DenmarkFramePainter;
    await scene(revealing: false, reduced: false);
    await scene(revealing: true, reduced: true);
    expect(painter().preset, DenmarkPreset.amalienborg);
    await scene(revealing: false, reduced: true);
    expect(painter().preset, DenmarkPreset.roundTower);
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
        home: const DenmarkReview(),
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
      MaterialApp(home: DenmarkScene(celebration: celebration)),
    );
    DenmarkFramePainter painter() =>
        (tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) => w is CustomPaint && w.painter is DenmarkFramePainter,
                  ),
                )
                .painter!
            as DenmarkFramePainter);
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
        DenmarkPreset preset = DenmarkPreset.amalienborg,
        bool revealing = false,
        int celebration = 0,
      }) => tester.pumpWidget(
        MaterialApp(
          home: DenmarkScene(
            preset: preset,
            revealing: revealing,
            celebration: celebration,
          ),
        ),
      );
      DenmarkFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is DenmarkFramePainter,
                    ),
                  )
                  .painter!
              as DenmarkFramePainter);
      await scene();
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      expect(find.text('Skip intro'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await scene(
        preset: DenmarkPreset.roundTower,
        revealing: true,
        celebration: 1,
      );
      expect(painter().preset, DenmarkPreset.amalienborg);
      final progress = painter().time.celebrationProgress;
      await tester.pump(const Duration(seconds: 8));
      expect(painter().time.celebrationProgress, progress);
      await scene(preset: DenmarkPreset.roundTower, celebration: 1);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().preset, DenmarkPreset.roundTower);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
