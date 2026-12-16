import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/britain_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/presentation/britain_artwork.dart';
import 'package:ruffle/features/media/presentation/britain_scene.dart';

void main() {
  testWidgets(
    'lighting variants darken the sky and replace rather than grow the cache',
    (tester) async {
      await tester.runAsync(() async {
        final art = BritainArtwork();
        await art.prepare();
        Future<List<int>> pixels(
          BritainPreset preset,
          BritainTimeOfDay light,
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
          for (final preset in BritainPreset.values) {
            final first = await pixels(preset, BritainTimeOfDay.daylight);
            var previous = 1000;
            for (final light in BritainTimeOfDay.values) {
              final data = await pixels(preset, light);
              expect(art.pictureCount, 9);
              expect(art.approximatePictureBytes, lessThan(512 * 1024));
              // Top-right unobstructed sky avoids moon, stars, lamps and host.
              if (preset != BritainPreset.montage) {
                final index = (10 * 320 + 305) * 4;
                final brightness =
                    data[index] + data[index + 1] + data[index + 2];
                expect(brightness, lessThan(previous));
                previous = brightness;
              }
              expect(data[3], 255);
              expect(data.last, 255);
            }
            expect(await pixels(preset, BritainTimeOfDay.daylight), first);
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
        BritainTimeOfDay light, {
        bool revealing = false,
        bool reduced = false,
      }) => tester.pumpWidget(
        MaterialApp(
          home: BritainScene(
            timeOfDay: light,
            revealing: revealing,
            reducedMotion: reduced,
          ),
        ),
      );
      BritainFramePainter painter() =>
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint && w.painter is BritainFramePainter,
                    ),
                  )
                  .painter!
              as BritainFramePainter;
      await scene(BritainTimeOfDay.daylight);
      await tester.tap(find.text('Skip intro'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await scene(BritainTimeOfDay.sunset, revealing: true);
      expect(painter().timeOfDay, BritainTimeOfDay.daylight);
      await scene(BritainTimeOfDay.sunset);
      expect(painter().timeOfDay, BritainTimeOfDay.daylight);
      await tester.pump(const Duration(seconds: 56));
      await tester.pump();
      expect(painter().timeOfDay, BritainTimeOfDay.sunset);
      await scene(BritainTimeOfDay.lateEvening, revealing: true, reduced: true);
      expect(painter().timeOfDay, BritainTimeOfDay.sunset);
      await scene(BritainTimeOfDay.lateEvening, reduced: true);
      expect(painter().timeOfDay, BritainTimeOfDay.lateEvening);
      expect(painter().role, SceneRole.poster);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
