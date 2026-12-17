import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/christmas_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/christmas_artwork.dart';
import 'package:ruffle/features/media/presentation/christmas_scene.dart';

import '../tool/christmas_review.dart';

void main() {
  test(
    'context anchors describe actual leaf scenes rather than invented props',
    () {
      expect(
        christmasContent[ChristmasPreset.tree]!.geometry.anchors.containsKey(
          SceneAnchor.vehicle,
        ),
        isFalse,
      );
      expect(
        christmasContent[ChristmasPreset.tree]!.geometry.anchors.containsKey(
          SceneAnchor.doorway,
        ),
        isFalse,
      );
      expect(
        christmasContent[ChristmasPreset.journey]!.geometry.anchors.containsKey(
          SceneAnchor.vehicle,
        ),
        isTrue,
      );
      expect(
        christmasContent[ChristmasPreset.village]!
            .geometry
            .anchors[SceneAnchor.doorway]!
            .x,
        .43,
      );
      expect(
        christmasContent[ChristmasPreset.montage]!.geometry.anchors.keys
            .toSet(),
        {SceneAnchor.host, SceneAnchor.ground, SceneAnchor.sky},
      );
    },
  );
  test('four original content sets validate, without replacing winter or registering the production catalogue', () {
    expect(ChristmasPreset.values.length, 4);
    expect(christmasContent.values.map((p) => p.key).toSet().length, 4);
    for (final preset in ChristmasPreset.values) {
      final definition = christmasContent[preset]!;
      expect(definition.validate(), isEmpty);
      expect(definition.renderers.nativeEffectLayers, 0);
      expect(BundledMedia.lookup(preset.key), isNotNull);
      final snow = christmasSnow(preset);
      final repeated = christmasSnow(preset);
      expect(snow.length, 72);
      expect(() => snow.clear(), throwsUnsupportedError);
      for (var i = 0; i < snow.length; i++) {
        expect(snow[i].position(17), repeated[i].position(17));
        expect(snow[i].position(28800), snow[i].position(0));
      }
    }
    for (final winter in WinterPreset.values) {
      expect(BundledMedia.isBackground(winter.key), isTrue);
    }
  });
  test('montage contains every sub-theme and bounded periodic dissolves', () {
    expect(
      christmasMoment(ChristmasPreset.montage, 0).scene,
      ChristmasPreset.tree,
    );
    expect(
      christmasMoment(ChristmasPreset.montage, 20).scene,
      ChristmasPreset.journey,
    );
    expect(
      christmasMoment(ChristmasPreset.montage, 40).scene,
      ChristmasPreset.village,
    );
    expect(christmasMoment(ChristmasPreset.montage, 19).blend, .5);
    expect(
      christmasMoment(ChristmasPreset.montage, 59).next,
      ChristmasPreset.tree,
    );
    for (var frame = 0; frame < 1800; frame++) {
      final t = frame / 30;
      final moment = christmasMoment(ChristmasPreset.montage, t);
      final later = christmasMoment(ChristmasPreset.montage, t + 28800);
      expect(later.scene, moment.scene);
      expect(later.blend, closeTo(moment.blend, 1e-10));
      expect(moment.blend, inInclusiveRange(0, 1));
    }
    expect(
      () => christmasMoment(ChristmasPreset.tree, double.nan),
      throwsArgumentError,
    );
  });
  testWidgets(
    'cut-out cache is bounded across frames/resizes and released on disposal',
    (tester) async {
      await tester.runAsync(() async {
        final art = ChristmasArtwork();
        await art.prepare();
        expect(art.host.imageCount, 21);
        expect(art.host.decodedBytes, lessThan(4 * 1024 * 1024));
        final recorder = ui.PictureRecorder();
        final c = Canvas(recorder);
        final snow = christmasSnow(ChristmasPreset.montage);
        for (var i = 0; i < 60; i++) {
          art.paint(
            c,
            const Size(640, 400),
            ChristmasPreset.montage,
            SceneRole.ambient,
            i.toDouble(),
            snow,
          );
          expect(art.pictureCount, 6);
          expect(art.sceneryBuilds, 3);
        }
        art.paint(
          c,
          const Size(400, 640),
          ChristmasPreset.tree,
          SceneRole.poster,
          0,
          snow,
        );
        expect(art.pictureCount, 6);
        expect(art.sceneryBuilds, 6);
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
      final art = ChristmasArtwork();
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
            child: ChristmasScene(
              paused: paused,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        ),
      );
      ChristmasFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter is ChristmasFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasFramePainter);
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
          home: ChristmasScene(
            preset: ChristmasPreset.montage,
            celebration: celebration,
          ),
        ),
      );
      ChristmasFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter is ChristmasFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasFramePainter);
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
        christmasMoment(painter().preset, painter().ambientSeconds).scene,
        ChristmasPreset.journey,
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
            home: ChristmasScene(
              preset: revealing || reduced
                  ? ChristmasPreset.journey
                  : ChristmasPreset.tree,
              revealing: revealing,
              reducedMotion: reduced,
            ),
          ),
        );
    ChristmasFramePainter painter() =>
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) =>
                        w is CustomPaint && w.painter is ChristmasFramePainter,
                  ),
                )
                .painter!
            as ChristmasFramePainter;
    await scene(revealing: false, reduced: false);
    await scene(revealing: true, reduced: true);
    expect(painter().preset, ChristmasPreset.tree);
    await scene(revealing: false, reduced: true);
    expect(painter().preset, ChristmasPreset.journey);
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
        home: const ChristmasReview(),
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
      MaterialApp(home: ChristmasScene(celebration: celebration)),
    );
    ChristmasFramePainter painter() =>
        (tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (w) =>
                        w is CustomPaint && w.painter is ChristmasFramePainter,
                  ),
                )
                .painter!
            as ChristmasFramePainter);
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
        ChristmasPreset preset = ChristmasPreset.tree,
        bool revealing = false,
        int celebration = 0,
      }) => tester.pumpWidget(
        MaterialApp(
          home: ChristmasScene(
            preset: preset,
            revealing: revealing,
            celebration: celebration,
          ),
        ),
      );
      ChristmasFramePainter painter() =>
          (tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter is ChristmasFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasFramePainter);
      await scene();
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      expect(find.text('Skip intro'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await scene(
        preset: ChristmasPreset.journey,
        revealing: true,
        celebration: 1,
      );
      expect(painter().preset, ChristmasPreset.tree);
      final progress = painter().time.celebrationProgress;
      await tester.pump(const Duration(seconds: 8));
      expect(painter().time.celebrationProgress, progress);
      await scene(preset: ChristmasPreset.journey, celebration: 1);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().preset, ChristmasPreset.journey);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
