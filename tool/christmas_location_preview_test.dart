// Offline representative-composition exporter. No catalogue or raffle access.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/christmas_location_theme.dart';
import 'package:ruffle/features/media/application/christmas_theme.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/presentation/christmas_location_artwork.dart';

void main() {
  testWidgets('export the five representative Christmas/location compositions', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final fontPath = Platform.environment['RUFFLE_REVIEW_FONT'];
      if (fontPath != null) {
        final font = FontLoader('ChristmasLocationReview')
          ..addFont(
            Future.value(
              ByteData.sublistView(await File(fontPath).readAsBytes()),
            ),
          );
        await font.load();
      }
      final output = Directory('build/m8-christmas-locations-preview');
      await output.create(recursive: true);
      final records = <Map<String, Object>>[];
      Future<void> save(
        String name,
        Size size,
        void Function(Canvas) draw,
      ) async {
        final recorder = ui.PictureRecorder();
        draw(Canvas(recorder));
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          expect(data.getUint8(3), 255);
          expect(data.getUint8(data.lengthInBytes - 1), 255);
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File('${output.path}/$name.png')
              .writeAsBytes(png.buffer.asUint8List());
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
              fontFamily: 'ChristmasLocationReview',
              fontSize: 13,
              color: Color(0xff293a44),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: width);
        p.paint(c, at);
        p.dispose();
      }

      for (final preset in ChristmasLocationPreset.values) {
        final art = ChristmasLocationArtwork(preset);
        await art.prepare();
        try {
          expect(art.host.cacheFailed, isFalse);
          for (final size in [
            const Size(640, 400),
            const Size(400, 640),
            const Size(320, 400),
          ]) {
            expect(christmasLocationCompatibility(preset, size), isEmpty);
            final thumb = Size(size.width / 2, size.height / 2);
            await save(
              '${preset.name}-${size.width.toInt()}x${size.height.toInt()}',
              Size(thumb.width * 4, (thumb.height + 28) * 4),
              (c) {
                c.drawColor(const Color(ChristmasColors.paper), BlendMode.src);
                for (final role in SceneRole.values) {
                  final duration = christmasLocationContent[preset]!
                      .timelines[role]!
                      .seconds;
                  final samples = role == SceneRole.ambient
                      ? [0.0, 12.0, 36.0, 59.97]
                      : List.generate(4, (i) => duration * i / 3);
                  for (var i = 0; i < 4; i++) {
                    final x = i * thumb.width,
                        y = role.index * (thumb.height + 28);
                    c.save();
                    c.translate(x, y);
                    c.clipRect(Offset.zero & thumb);
                    c.scale(.5);
                    art.paint(
                      c,
                      size,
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
                    for (final r in preset.base.geometry.quietRegions) {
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
              },
            );
          }
          for (final light in ChristmasTimeOfDay.values) {
            for (final size in [const Size(1280, 800), const Size(800, 1280)]) {
              await save(
                'poster-${preset.name}-${light.name}-${size.width.toInt()}x${size.height.toInt()}',
                size,
                (c) =>
                    art.paint(c, size, SceneRole.poster, 0, timeOfDay: light),
              );
              records.add({
                'key': preset.key,
                'base': preset.base.key,
                'overlay': christmasLocationOverlays[preset]!.key,
                'lighting': light.name,
                'viewport': [size.width, size.height],
                'compatibility': christmasLocationCompatibility(preset, size),
                'particles': 0,
                'ownedPictures': art.pictureCount,
                'overlayPictures': art.overlayPictureCount,
                'approximatePictureCommandBytes': art.approximatePictureBytes,
                'hostTextures': art.host.imageCount,
                'hostDecodedBytes': art.host.decodedBytes,
              });
            }
          }
          for (final view in [const Size(640, 400), const Size(400, 640)]) {
            await save(
              'lighting-${preset.name}-${view.width.toInt()}x${view.height.toInt()}',
              Size(view.width * 2, (view.height + 28) * 2),
              (c) {
                c.drawColor(const Color(ChristmasColors.paper), BlendMode.src);
                for (final light in ChristmasTimeOfDay.values) {
                  final x = (light.index % 2) * view.width,
                      y = (light.index ~/ 2) * (view.height + 28);
                  c.save();
                  c.translate(x, y);
                  c.clipRect(Offset.zero & view);
                  art.paint(c, view, SceneRole.poster, 0, timeOfDay: light);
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
          final frames = Directory('${output.path}/${preset.name}-frames');
          await frames.create(recursive: true);
          for (var i = 0; i < 120; i++) {
            await save(
              '${preset.name}-frames/${i.toString().padLeft(3, '0')}',
              const Size(640, 400),
              (c) =>
                  art.paint(c, const Size(640, 400), SceneRole.ambient, i / 2),
            );
          }
        } finally {
          art.dispose();
        }
        expect(art.pictureCount, 0);
        expect(art.host.imageCount, 0);
      }
      // Overview uses the same exported procedural posters, without another host.
      for (final portrait in [false, true]) {
        final view = portrait ? const Size(320, 512) : const Size(512, 320);
        final images = <ui.Image>[];
        try {
          for (final preset in ChristmasLocationPreset.values) {
            final path =
                '${output.path}/poster-${preset.name}-earlyEvening-${portrait ? '800x1280' : '1280x800'}.png';
            final codec = await ui.instantiateImageCodec(
              await File(path).readAsBytes(),
            );
            try {
              images.add((await codec.getNextFrame()).image);
            } finally {
              codec.dispose();
            }
          }
          await save(
            'overview-${portrait ? 'portrait' : 'landscape'}',
            Size(view.width * 3, (view.height + 38) * 2),
            (c) {
              c.drawColor(const Color(ChristmasColors.paper), BlendMode.src);
              for (var i = 0; i < images.length; i++) {
                final x = (i % 3) * view.width,
                    y = (i ~/ 3) * (view.height + 38),
                    img = images[i];
                c.drawImageRect(
                  img,
                  Rect.fromLTWH(
                    0,
                    0,
                    img.width.toDouble(),
                    img.height.toDouble(),
                  ),
                  Rect.fromLTWH(x, y, view.width, view.height),
                  Paint(),
                );
                label(
                  c,
                  ChristmasLocationPreset.values[i].title,
                  Offset(x + 8, y + view.height + 8),
                  view.width - 16,
                );
              }
            },
          );
        } finally {
          for (final image in images) {
            image.dispose();
          }
        }
      }
      await File('${output.path}/manifest.json').writeAsString(
        '${const JsonEncoder.withIndent('  ').convert({'workItem': 'RUFFLE-ME-M8-11', 'contractVersion': 1, 'artApproval': 'pending owner review of five Christmas/location compositions', 'publication': 'authoring only; production bundling remains #54', 'records': records})}\n',
      );
    });
  });
}
