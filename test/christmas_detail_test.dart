import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/christmas_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/christmas_artwork.dart';
import 'package:ruffle/features/media/presentation/christmas_scene.dart';

void main() {
  testWidgets(
    'lighting variants darken the sky and replace rather than grow the cache',
    (tester) async {
      await tester.runAsync(() async {
        final art = ChristmasArtwork();
        await art.prepare();
        Future<List<int>> pixels(
          ChristmasPreset preset,
          ChristmasTimeOfDay light,
        ) async {
          final recorder = ui.PictureRecorder();
          art.paint(
            Canvas(recorder),
            const Size(320, 200),
            preset,
            SceneRole.poster,
            0,
            christmasSnow(preset),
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
          for (final preset in ChristmasPreset.values) {
            final first = await pixels(preset, ChristmasTimeOfDay.daylight);
            var previous = 1000;
            for (final light in ChristmasTimeOfDay.values) {
              final data = await pixels(preset, light);
              expect(art.pictureCount, 6);
              expect(art.approximatePictureBytes, lessThan(512 * 1024));
              // Top-right unobstructed sky avoids moon, stars, lamps and host.
              if (preset != ChristmasPreset.montage) {
                final index = (10 * 320 + 305) * 4;
                final brightness =
                    data[index] + data[index + 1] + data[index + 2];
                expect(brightness, lessThan(previous));
                previous = brightness;
              }
              expect(data[3], 255);
              expect(data.last, 255);
            }
            expect(await pixels(preset, ChristmasTimeOfDay.daylight), first);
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
        ChristmasTimeOfDay light, {
        bool revealing = false,
        bool reduced = false,
      }) => tester.pumpWidget(
        MaterialApp(
          home: ChristmasScene(
            timeOfDay: light,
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
                          w is CustomPaint &&
                          w.painter is ChristmasFramePainter,
                    ),
                  )
                  .painter!
              as ChristmasFramePainter;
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
  testWidgets('indoor snowfall stays outside the window', (tester) async {
    await tester.runAsync(() async {
      final art = ChristmasArtwork();
      await art.prepare();
      Future<List<int>> pixels(bool snow) async {
        final recorder = ui.PictureRecorder();
        art.paint(
          Canvas(recorder),
          const Size(320, 200),
          ChristmasPreset.tree,
          SceneRole.poster,
          0,
          snow
              ? const [WinterFlake(.09, .25, 3, 2), WinterFlake(.90, .92, 3, 2)]
              : [],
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
        final withSnow = await pixels(true), withoutSnow = await pixels(false);
        var indoorChanges = 0, outdoorChanges = 0;
        for (var y = 0; y < 200; y++) {
          for (var x = 0; x < 320; x++) {
            final i = (y * 320 + x) * 4;
            if (withSnow[i] != withoutSnow[i] ||
                withSnow[i + 1] != withoutSnow[i + 1] ||
                withSnow[i + 2] != withoutSnow[i + 2]) {
              if (x >= 16 && x <= 100 && y >= 38 && y <= 100) {
                outdoorChanges++;
              } else {
                indoorChanges++;
              }
            }
          }
        }
        expect(indoorChanges, 0);
        expect(outdoorChanges, greaterThan(0));
      } finally {
        art.dispose();
      }
    });
  });
  testWidgets('montage snow dissolves with outdoor scenes in both directions', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final art = ChristmasArtwork();
      await art.prepare();
      Future<List<int>> pixels(
        ChristmasPreset preset,
        double seconds,
        bool snow,
      ) async {
        final recorder = ui.PictureRecorder();
        art.paint(
          Canvas(recorder),
          const Size(320, 200),
          preset,
          SceneRole.ambient,
          seconds,
          snow ? const [WinterFlake(.90, .92, 3, 0)] : const [],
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

      Future<int> snowDifference(ChristmasPreset preset, double seconds) async {
        final withSnow = await pixels(preset, seconds, true);
        final withoutSnow = await pixels(preset, seconds, false);
        var difference = 0;
        // Clear foreground floor away from the window and every actor.
        for (var y = 178; y < 191; y++) {
          for (var x = 270; x < 298; x++) {
            for (var channel = 0; channel < 3; channel++) {
              final i = (y * 320 + x) * 4 + channel;
              difference += (withSnow[i] - withoutSnow[i]).abs();
            }
          }
        }
        return difference;
      }

      try {
        for (final sample in [
          (19.0, ChristmasPreset.journey),
          (59.0, ChristmasPreset.village),
        ]) {
          final leaf = await snowDifference(sample.$2, sample.$1);
          expect(leaf, greaterThan(0));
          final montage = await snowDifference(
            ChristmasPreset.montage,
            sample.$1,
          );
          expect(
            montage / leaf,
            closeTo(.5, .08),
            reason:
                'weather must share the half-dissolved outdoor layer at ${sample.$1}s',
          );
        }
      } finally {
        art.dispose();
      }
    });
  });
}
