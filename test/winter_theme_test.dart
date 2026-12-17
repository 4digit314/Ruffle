import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/bundled_media.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/winter_scene.dart';

void main() {
  test('versioned winter presets resolve as offline backgrounds and loop without history', () {
    expect(WinterPreset.values.map((p) => p.key).toSet().length, 3);
    for (final preset in WinterPreset.values) {
      expect(BundledMedia.isBackground(preset.key), isTrue);
      expect(BundledMedia.lookup(preset.key)!.asset, isNull);
      final flakes = winterSnow(preset);
      expect(flakes.length, inInclusiveRange(1, 160));
      final regenerated = winterSnow(preset);
      for (var i = 0; i < flakes.length; i++) {
        expect(flakes[i].position(17), regenerated[i].position(17));
        final start = flakes[i].position(0);
        expect(flakes[i].position(60 * 60 * 8), start);
        final end = flakes[i].position(60 - .000001);
        final dx = (start.x - end.x).abs();
        final dy = (start.y - end.y).abs();
        expect(dx < .00001 || dx > .99999, isTrue);
        expect(dy < .00001 || dy > .99999, isTrue);
      }
    }
  });

  testWidgets(
    'winter freezes on pause, background, reduced motion and disabled tickers',
    (tester) async {
      Future<void> scene({
        bool paused = false,
        bool reduced = false,
        bool ticker = true,
      }) => tester.pumpWidget(
        MaterialApp(
          home: TickerMode(
            enabled: ticker,
            child: WinterScene(paused: paused, reducedMotion: reduced),
          ),
        ),
      );
      double phase() =>
          (tester
                      .widget<CustomPaint>(
                        find.byWidgetPredicate(
                          (w) =>
                              w is CustomPaint &&
                              w.painter is WinterSnowPainter,
                        ),
                      )
                      .painter!
                  as WinterSnowPainter)
              .time
              .value;
      await scene();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(phase(), greaterThan(0));
      await scene(paused: true);
      final paused = phase();
      await tester.pump(const Duration(seconds: 2));
      expect(phase(), paused);
      await scene();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      final inactive = phase();
      await tester.pump(const Duration(seconds: 2));
      expect(phase(), inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await scene(reduced: true);
      final reduced = phase();
      await tester.pump(const Duration(seconds: 2));
      expect(phase(), reduced);
      await scene(ticker: false);
      final disabled = phase();
      await tester.pump(const Duration(seconds: 2));
      expect(phase(), disabled);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('winter fills landscape and portrait; save review previews', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final size in [const Size(1280, 800), const Size(800, 1280)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: const ValueKey('preview'),
            child: const WinterScene(reducedMotion: true),
          ),
        ),
      );
      expect(tester.getSize(find.byType(WinterScene)), size);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('preview')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File(
          'build/m8-previews/winter-${size.width.toInt()}x${size.height.toInt()}.png',
        );
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('intro is skippable and celebration stays frozen on pause', (tester) async {
    Future<void> scene({bool paused=false,int celebration=0})=>tester.pumpWidget(MaterialApp(
      home:WinterScene(paused:paused,celebration:celebration),
    ));
    await scene();
    expect(find.text('Skip intro'),findsOneWidget);
    await tester.tap(find.text('Skip intro'));await tester.pump();
    expect(find.text('Skip intro'),findsNothing);
    await scene(paused:true,celebration:1);
    await tester.pump(const Duration(seconds:4));
    await scene();await tester.pump(const Duration(seconds:4));
    expect(find.text('Skip intro'),findsNothing);
    await tester.pumpWidget(const SizedBox());expect(tester.takeException(),isNull);
  });
}
