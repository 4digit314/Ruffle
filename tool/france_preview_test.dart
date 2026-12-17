// Offline art-review exporter; no app catalogue registration or raffle data.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/france_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/presentation/france_artwork.dart';

void main() {
  testWidgets('export all France content roles and original-art posters', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final fontPath = Platform.environment['RUFFLE_REVIEW_FONT'];
      if (fontPath != null) {
        final font = FontLoader('FranceReview')
          ..addFont(
            Future.value(
              ByteData.sublistView(await File(fontPath).readAsBytes()),
            ),
          );
        await font.load();
      }
      final output = Directory('build/m8-france-preview');
      await output.create(recursive: true);
      final records = <Map<String, Object>>[];
      final lightingRecords = <Map<String, Object>>[];
      Future<void> save(
        String name,
        Size size,
        void Function(Canvas) draw,
      ) async {
        final recorder = ui.PictureRecorder();
        final c = Canvas(recorder);
        draw(c);
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        try {
          final pixels = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          expect(
            pixels!.getUint8(3),
            255,
            reason: 'edge-to-edge opaque artwork',
          );
          expect(pixels.getUint8(pixels.lengthInBytes - 1), 255);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${output.path}/$name.png')
              .writeAsBytes(png!.buffer.asUint8List());
        } finally {
          image.dispose();
          picture.dispose();
        }
      }

      void label(Canvas c, String text, Offset at, double width) {
        final p = TextPainter(
          text: TextSpan(
            text: text,
            style: const TextStyle(
              fontFamily: 'FranceReview',
              fontSize: 13,
              color: Color(0xff293a44),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: width);
        p.paint(c, at);
        p.dispose();
      }

      final art = FranceArtwork();
      await art.prepare();
      try {
        expect(art.host.cacheFailed, isFalse);
        for (final preset in FrancePreset.values) {
          final definition = franceContent[preset]!;
          expect(definition.validate(), isEmpty);
          for (final size in [
            const Size(640, 400),
            const Size(400, 640),
            const Size(320, 400),
          ]) {
            final thumb = Size(size.width / 2, size.height / 2);
            final columns = preset == FrancePreset.montage ? 7 : 4;
            final sheet = Size(thumb.width * columns, (thumb.height + 28) * 4);
            final name =
                '${preset.name}-${size.width.toInt()}x${size.height.toInt()}';
            await save(name, sheet, (c) {
              c.drawColor(const Color(0xfff0e5cf), BlendMode.src);
              for (final role in SceneRole.values) {
                final duration = definition.timelines[role]!.seconds;
                final samples = role == SceneRole.ambient
                    ? (preset == FrancePreset.montage
                          ? [4.5, 13.5, 22.5, 31.5, 40.0, 48.0, 56.0]
                          : [0.0, 12.0, 34.0, 59.97])
                    : List.generate(
                        columns,
                        (i) => duration * i / (columns - 1),
                      );
                for (var i = 0; i < columns; i++) {
                  final x = i * thumb.width,
                      y = role.index * (thumb.height + 28);
                  c.save();
                  c.translate(x, y);
                  c.clipRect(Offset.zero & thumb);
                  c.scale(.5);
                  art.paint(
                    c,
                    size,
                    preset,
                    role,
                    samples[i],
                    ambientSeconds: role == SceneRole.celebration
                        ? 30 + samples[i]
                        : samples[i],
                  );
                  final guide = Paint()
                    ..color = const Color(0xaae2bc73)
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 1;
                  for (final r in definition.geometry.quietRegions) {
                    c.drawRect(r.inViewport(size), guide);
                  }
                  c.restore();
                  label(
                    c,
                    '${role.name} ${samples[i].toStringAsFixed(2)}s',
                    Offset(x + 5, y + thumb.height + 5),
                    thumb.width - 10,
                  );
                }
              }
            });
            records.add({
              'key': definition.key,
              'sheet': '$name.png',
              'viewport': [size.width, size.height],
              'roles': {
                for (final t in definition.timelines.values)
                  t.role.name: t.seconds,
              },
              'seeds': {
                'weather': definition.seeds.weather,
                'host': definition.seeds.host,
                'overlay': definition.seeds.overlay,
              },
              'renderer': 'flutter',
              'nativeLayers': definition.renderers.nativeEffectLayers,
              'particles': definition.particles,
              'celebrationAmbientStartSeconds': 30,
              'ownedPictures': art.pictureCount,
              'approximatePictureCommandBytes': art.approximatePictureBytes,
              'hostTextures': art.host.imageCount,
              'hostDecodedBytes': art.host.decodedBytes,
              'anchors': {
                for (final entry in definition.geometry.anchors.entries)
                  entry.key.name: {
                    'x': entry.value.x,
                    'y': entry.value.y,
                    'space': entry.value.space.name,
                  },
              },
              'validationErrors': definition.validate(),
            });
          }
          for (final size in [const Size(1280, 800), const Size(800, 1280)]) {
            await save(
              'poster-${preset.name}-${size.width.toInt()}x${size.height.toInt()}',
              size,
              (c) => art.paint(c, size, preset, SceneRole.poster, 0),
            );
          }
        }
        // Four fixed lighting alternatives per composition, not a rapid day/night loop.
        for (final preset in FrancePreset.values) {
          final views = [
            const Size(640, 400),
            if (preset == FrancePreset.eiffel || preset == FrancePreset.louvre)
              const Size(400, 640),
          ];
          for (final view in views) {
            await save(
              'lighting-${preset.name}-${view.width.toInt()}x${view.height.toInt()}',
              Size(view.width * 2, (view.height + 28) * 2),
              (c) {
                c.drawColor(const Color(0xfff0e5cf), BlendMode.src);
                for (final light in FranceTimeOfDay.values) {
                  final x = (light.index % 2) * view.width;
                  final y = (light.index ~/ 2) * (view.height + 28);
                  c.save();
                  c.translate(x, y);
                  c.clipRect(Offset.zero & view);
                  art.paint(
                    c,
                    view,
                    preset,
                    SceneRole.poster,
                    0,
                    timeOfDay: light,
                  );
                  lightingRecords.add({
                    'preset': preset.name,
                    'timeOfDay': light.name,
                    'viewport': [view.width, view.height],
                    'ownedPictures': art.pictureCount,
                    'approximatePictureCommandBytes':
                        art.approximatePictureBytes,
                  });
                  c.restore();
                  label(
                    c,
                    light.label,
                    Offset(x + 8, y + view.height + 5),
                    view.width - 16,
                  );
                }
              },
            );
          }
          if (preset == FrancePreset.eiffel || preset == FrancePreset.louvre) {
            for (final light in FranceTimeOfDay.values.skip(1)) {
              for (final size in [
                const Size(1280, 800),
                const Size(800, 1280),
              ]) {
                await save(
                  'poster-${preset.name}-${light.name}-${size.width.toInt()}x${size.height.toInt()}',
                  size,
                  (c) => art.paint(
                    c,
                    size,
                    preset,
                    SceneRole.poster,
                    0,
                    timeOfDay: light,
                  ),
                );
              }
            }
          }
        }
        // Full 60-second loops at 2 fps: montage, arrival/basket and harvest cart.
        for (final preset in [
          FrancePreset.montage,
          FrancePreset.loire,
          FrancePreset.harvest,
        ]) {
          final name = switch (preset) {
            FrancePreset.montage => 'montage',
            FrancePreset.loire => 'chateau',
            _ => 'harvest',
          };
          final frames = Directory('${output.path}/$name-frames');
          await frames.create(recursive: true);
          for (var i = 0; i < 120; i++) {
            await save(
              '$name-frames/${i.toString().padLeft(3, '0')}',
              const Size(640, 400),
              (c) => art.paint(
                c,
                const Size(640, 400),
                preset,
                SceneRole.ambient,
                i / 2,
                timeOfDay: preset == FrancePreset.loire
                    ? FranceTimeOfDay.earlyEvening
                    : FranceTimeOfDay.sunset,
              ),
            );
          }
        }
      } finally {
        art.dispose();
      }
      expect(art.pictureCount, 0);
      expect(art.host.imageCount, 0);
      await File('${output.path}/manifest.json').writeAsString(
        '${const JsonEncoder.withIndent('  ').convert({
          'workItem': 'RUFFLE-ME-M8-09',
          'contractVersion': 1,
          'artApproval': 'owner approved revised artwork and all lighting options on 16 December 2026',
          'lightingOptions': FranceTimeOfDay.values.map((l) => l.name).toList(),
          'motionLighting': {'montage': 'sunset', 'chateau': 'earlyEvening', 'harvest': 'sunset'},
          'publication': 'authoring only; production bundling remains #54',
          'records': records,
          'lightingRecords': lightingRecords,
        })}\n',
      );
    });
  });
}
