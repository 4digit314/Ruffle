import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/christmas_location_theme.dart';
import 'package:ruffle/features/media/application/christmas_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/presentation/christmas_location_artwork.dart';
import 'package:ruffle/features/media/presentation/christmas_location_scene.dart';

import '../tool/christmas_location_review.dart';

Future<List<int>> pixels(Size size, void Function(Canvas) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final picture = rec.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  try {
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    return data.buffer
        .asUint8List(data.offsetInBytes, data.lengthInBytes)
        .toList();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  test('exactly five representative compositions preserve base identity and budgets', () {
    expect(ChristmasLocationPreset.values.length, 5);
    expect(christmasLocationContent.values.map((p) => p.key).toSet().length, 5);
    expect(() => christmasLocationContent.clear(), throwsUnsupportedError);
    for (final preset in ChristmasLocationPreset.values) {
      final p = christmasLocationContent[preset]!,
          base = preset.base,
          overlay = christmasLocationOverlays[preset]!;
      expect(p.validate(), isEmpty);
      expect(p.key, isNot(base.key));
      expect(BundledMedia.lookup(p.key), isNotNull);
      expect(p.skin, base.skin);
      expect(p.rigVersion, base.rigVersion);
      expect(p.geometry, same(base.geometry));
      expect(p.seeds.host, base.seeds.host);
      expect(p.seeds.weather, base.seeds.weather);
      expect(p.seeds.overlay, isNot(base.seeds.overlay));
      expect(
        p.timelines[SceneRole.ambient],
        same(base.timelines[SceneRole.ambient]),
      );
      expect(p.particles + overlay.particles, 0);
      expect(overlay.usesSnow, isFalse);
      expect(p.renderers.nativeEffectLayers, 0);
      for (final size in [
        const Size(1280, 800),
        const Size(800, 1280),
        const Size(320, 400),
        const Size(320, 1280),
      ]) {
        expect(christmasLocationCompatibility(preset, size), isEmpty);
      }
      for (final r in overlay.occupiedRegions) {
        expect(r.valid, isTrue);
        expect(base.geometry.quietRegions.any(r.overlaps), isFalse);
      }
    }
  });
  testWidgets(
    'overlay leaves host central controls and bottom controls transparent',
    (tester) async {
      await tester.runAsync(() async {
        for (final preset in ChristmasLocationPreset.values) {
          final art = ChristmasLocationArtwork(preset);
          try {
            for (final size in [const Size(320, 200), const Size(200, 320)]) {
              for (final light in ChristmasTimeOfDay.values) {
                final data = await pixels(
                  size,
                  (c) => art.paintOverlay(c, size, 22, timeOfDay: light),
                );
                for (var y = 0; y < size.height; y++) {
                  for (var x = 0; x < size.width; x++) {
                    final norm = Offset(x / size.width, y / size.height);
                    final reserved = preset.base.geometry.quietRegions.any(
                      (r) => r.inViewport(const Size(1, 1)).contains(norm),
                    );
                    final hostArea = x / size.width >= .715;
                    final musicianArea =
                        preset == ChristmasLocationPreset.france &&
                        norm.dx >= .55 &&
                        norm.dx < .7;
                    if (reserved || hostArea || musicianArea) {
                      expect(
                        data[(y * size.width.toInt() + x) * 4 + 3],
                        0,
                        reason:
                            '${preset.name} ${light.name}: overlay must preserve host/UI',
                      );
                    }
                  }
                }
                expect(art.overlayPictureCount, 1);
              }
            }
          } finally {
            art.dispose();
          }
        }
      });
    },
  );
  testWidgets(
    'one prepared host and bounded replacement pictures per composition',
    (tester) async {
      await tester.runAsync(() async {
        for (final preset in ChristmasLocationPreset.values) {
          final art = ChristmasLocationArtwork(preset);
          await art.prepare();
          try {
            expect(art.host.imageCount, 21);
            expect(art.host.decodedBytes, lessThan(4 * 1024 * 1024));
            for (final light in ChristmasTimeOfDay.values) {
              for (final size in [const Size(640, 400), const Size(400, 640)]) {
                final rec = ui.PictureRecorder();
                final canvas = Canvas(rec);
                for (var frame = 0; frame < 60; frame++) {
                  art.paint(
                    canvas,
                    size,
                    SceneRole.ambient,
                    frame.toDouble(),
                    timeOfDay: light,
                  );
                  expect(art.pictureCount, lessThanOrEqualTo(10));
                  expect(art.overlayPictureCount, 1);
                }
                rec.endRecording().dispose();
                expect(art.approximatePictureBytes, lessThan(512 * 1024));
              }
            }
            expect(art.overlayBuilds, 8);
          } finally {
            art.dispose();
            art.dispose();
          }
          expect(art.pictureCount, 0);
          expect(art.host.imageCount, 0);
        }
      });
    },
  );
  testWidgets(
    'all five rendered compositions loop seamlessly and remain opaque',
    (tester) async {
      await tester.runAsync(() async {
        for (final preset in ChristmasLocationPreset.values) {
          final art = ChristmasLocationArtwork(preset);
          await art.prepare();
          try {
            const size = Size(320, 200);
            final first = await pixels(
              size,
              (c) => art.paint(c, size, SceneRole.ambient, 0),
            );
            final last = await pixels(
              size,
              (c) => art.paint(c, size, SceneRole.ambient, 59.999999),
            );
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
              lessThan(60),
              reason:
                  '${preset.name}: base and Christmas layer must meet at wrap',
            );
          } finally {
            art.dispose();
          }
        }
      });
    },
  );
  testWidgets(
    'poster freezes reflections and lighting round trips deterministically',
    (tester) async {
      await tester.runAsync(() async {
        final art = ChristmasLocationArtwork(
          ChristmasLocationPreset.copenhagen,
        );
        await art.prepare();
        try {
          const size = Size(320, 200);
          final first = await pixels(
            size,
            (c) => art.paint(c, size, SceneRole.poster, 0),
          );
          expect(
            await pixels(size, (c) => art.paint(c, size, SceneRole.poster, 40)),
            first,
          );
          await pixels(
            size,
            (c) => art.paint(
              c,
              size,
              SceneRole.poster,
              0,
              timeOfDay: ChristmasTimeOfDay.daylight,
            ),
          );
          expect(
            await pixels(size, (c) => art.paint(c, size, SceneRole.poster, 0)),
            first,
          );
        } finally {
          art.dispose();
        }
      });
    },
  );
  testWidgets('disposing pending base preparation frees the single rig', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final preset in ChristmasLocationPreset.values) {
        final art = ChristmasLocationArtwork(preset);
        final preparing = art.prepare();
        art.dispose();
        await preparing;
        expect(art.host.imageCount, 0);
        expect(art.pictureCount, 0);
      }
    });
  });
  testWidgets(
    'lighting changes stay frozen during reveal then apply with the queued scene',
    (tester) async {
      Future<void> scene(
        ChristmasTimeOfDay light, {
        bool revealing = false,
        bool reduced = false,
      }) => tester.pumpWidget(
        MaterialApp(
          home: ChristmasLocationScene(
            timeOfDay: light,
            revealing: revealing,
            reducedMotion: reduced,
          ),
        ),
      );
      ChristmasLocationFramePainter painter() =>
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter is ChristmasLocationFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasLocationFramePainter;
      await scene(ChristmasTimeOfDay.daylight);
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await scene(ChristmasTimeOfDay.sunset, revealing: true);
      expect(painter().timeOfDay, ChristmasTimeOfDay.daylight);
      await scene(ChristmasTimeOfDay.sunset);
      expect(painter().timeOfDay, ChristmasTimeOfDay.daylight);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().timeOfDay, ChristmasTimeOfDay.sunset);
      await scene(
        ChristmasTimeOfDay.lateEvening,
        revealing: true,
        reduced: true,
      );
      expect(painter().timeOfDay, ChristmasTimeOfDay.sunset);
      await scene(ChristmasTimeOfDay.lateEvening, reduced: true);
      expect(painter().timeOfDay, ChristmasTimeOfDay.lateEvening);
      expect(painter().role, SceneRole.poster);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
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
            child: ChristmasLocationScene(
              paused: paused,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        ),
      );
      ChristmasLocationFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter is ChristmasLocationFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasLocationFramePainter);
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
    'switching location releases old base and only the latest preparation can resume',
    (tester) async {
      Future<void> scene(ChristmasLocationPreset preset) => tester.pumpWidget(
        MaterialApp(home: ChristmasLocationScene(preset: preset)),
      );
      ChristmasLocationFramePainter painter() =>
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter is ChristmasLocationFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasLocationFramePainter;
      await scene(ChristmasLocationPreset.london);
      final first = painter().artwork;
      await scene(ChristmasLocationPreset.tallinn);
      final second = painter().artwork;
      expect(first.pictureCount, 0);
      expect(first.host.imageCount, 0);
      await scene(ChristmasLocationPreset.copenhagen);
      expect(second.pictureCount, 0);
      expect(second.host.imageCount, 0);
      expect(painter().preset, ChristmasLocationPreset.copenhagen);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('celebration keeps the canal and overlay on ambient world time', (
    tester,
  ) async {
    Future<void> scene(int celebration) => tester.pumpWidget(
      MaterialApp(
        home: ChristmasLocationScene(
          preset: ChristmasLocationPreset.copenhagen,
          celebration: celebration,
        ),
      ),
    );
    ChristmasLocationFramePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) =>
                        w is CustomPaint &&
                        w.painter is ChristmasLocationFramePainter,
                  ),
                )
                .painter!
            as ChristmasLocationFramePainter;
    await scene(0);
    await tester.tap(find.text('Skip intro'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    final world = painter().ambientSeconds;
    await scene(1);
    expect(painter().role, SceneRole.celebration);
    expect(painter().seconds, 0);
    expect(painter().ambientSeconds, world);
    await tester.pump(const Duration(seconds: 1));
    expect(painter().ambientSeconds, greaterThan(world));
    expect(painter().seconds, closeTo(1, .05));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
  testWidgets('queued preset applies after reveal without a moving clock', (
    tester,
  ) async {
    Future<void> scene({required bool revealing, required bool reduced}) =>
        tester.pumpWidget(
          MaterialApp(
            home: ChristmasLocationScene(
              preset: revealing || reduced
                  ? ChristmasLocationPreset.germany
                  : ChristmasLocationPreset.france,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        );
    ChristmasLocationFramePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) =>
                        w is CustomPaint &&
                        w.painter is ChristmasLocationFramePainter,
                  ),
                )
                .painter!
            as ChristmasLocationFramePainter;
    await scene(revealing: false, reduced: false);
    await scene(revealing: true, reduced: true);
    expect(painter().preset, ChristmasLocationPreset.france);
    await scene(revealing: false, reduced: true);
    expect(painter().preset, ChristmasLocationPreset.germany);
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
        home: const ChristmasLocationReview(),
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
      MaterialApp(home: ChristmasLocationScene(celebration: celebration)),
    );
    ChristmasLocationFramePainter painter() =>
        (tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) =>
                        w is CustomPaint &&
                        w.painter is ChristmasLocationFramePainter,
                  ),
                )
                .painter!
            as ChristmasLocationFramePainter);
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
        ChristmasLocationPreset preset = ChristmasLocationPreset.france,
        bool revealing = false,
        int celebration = 0,
      }) => tester.pumpWidget(
        MaterialApp(
          home: ChristmasLocationScene(
            preset: preset,
            revealing: revealing,
            celebration: celebration,
          ),
        ),
      );
      ChristmasLocationFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter is ChristmasLocationFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasLocationFramePainter);
      await scene();
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      expect(find.text('Skip intro'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await scene(
        preset: ChristmasLocationPreset.germany,
        revealing: true,
        celebration: 1,
      );
      expect(painter().preset, ChristmasLocationPreset.france);
      final progress = painter().time.celebrationProgress;
      await tester.pump(const Duration(seconds: 8));
      expect(painter().time.celebrationProgress, progress);
      await scene(preset: ChristmasLocationPreset.germany, celebration: 1);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().preset, ChristmasLocationPreset.germany);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
