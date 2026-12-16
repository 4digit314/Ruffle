// Offline review exporter. Run with flutter test, never loaded by the app.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/scene_contract.dart';
import 'package:ruffle/features/media/application/winter_scene_contract.dart';
import 'package:ruffle/features/media/application/winter_theme.dart';
import 'package:ruffle/features/media/presentation/host_rig.dart';
import 'package:ruffle/features/media/presentation/winter_scene.dart';

void main() {
  testWidgets('export deterministic winter contract contact sheets', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final fontPath = Platform.environment['RUFFLE_REVIEW_FONT'];
      if (fontPath != null) {
        final font = FontLoader('M8ContractPreview')
          ..addFont(
            Future.value(
              ByteData.sublistView(await File(fontPath).readAsBytes()),
            ),
          );
        await font.load();
      }
      final output = Directory('build/m8-contract-preview');
      await output.create(recursive: true);
      final records = <Map<String, Object>>[];
      for (final preset in WinterPreset.values) {
        final contract = winterScenePreset(preset);
        expect(contract.validate(), isEmpty);
        final artwork = HostArtwork(contract.skin);
        await artwork.prepare();
        try {
          expect(artwork.cacheFailed, isFalse);
          for (final size in [
            const Size(640, 400),
            const Size(400, 640),
            const Size(320, 400),
          ]) {
            final thumb = Size(size.width / 2, size.height / 2);
            final width = (thumb.width * 4).toInt();
            final height = ((thumb.height + 28) * 4).toInt();
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder);
            canvas.drawColor(const Color(0xfff3efe7), BlendMode.src);
            for (final role in SceneRole.values) {
              final duration = contract.timelines[role]!.seconds;
              for (var sample = 0; sample < 4; sample++) {
                final seconds = role == SceneRole.ambient
                    ? [
                        0.0,
                        15.0,
                        40.0,
                        winterAmbientSeconds - 1 / sceneStepsPerSecond,
                      ][sample]
                    : duration * sample / 3;
                final column = sample * thumb.width;
                final row = role.index * (thumb.height + 28);
                canvas.save();
                canvas.translate(column, row);
                canvas.clipRect(Offset.zero & thumb);
                canvas.scale(.5);
                WinterSceneryPainter(preset).paint(canvas, size);
                final snowPaint = Paint()..color = const Color(0xcceff7ff);
                for (final snow in winterSnow(preset)) {
                  final p = snow.position(
                    role == SceneRole.poster ? 0 : seconds,
                  );
                  canvas.drawCircle(
                    Offset(p.x * size.width, p.y * size.height),
                    snow.radius,
                    snowPaint,
                  );
                }
                paintWinterHostFrame(
                  canvas,
                  size,
                  artwork,
                  seconds: seconds,
                  variation: contract.seeds.host,
                  static: role == SceneRole.poster,
                  introProgress: role == SceneRole.intro
                      ? seconds / duration
                      : null,
                  celebrationProgress: role == SceneRole.celebration
                      ? seconds / duration
                      : null,
                );
                // Review guides are exported only; Flutter owns actual UI bounds.
                final guide = Paint()
                  ..color = const Color(0xffe6ca8e)
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2;
                for (final region in contract.geometry.quietRegions) {
                  canvas.drawRect(region.inViewport(size), guide);
                }
                final host = contract.geometry.project(
                  contract.geometry.anchors[SceneAnchor.host]!,
                  size,
                );
                canvas.drawCircle(host, 5, guide);
                canvas.restore();
                final text = TextPainter(
                  text: TextSpan(
                    text: '${role.name} ${seconds.toStringAsFixed(2)}s',
                    style: const TextStyle(
                      fontFamily: 'M8ContractPreview',
                      fontSize: 13,
                      color: Color(0xff263c50),
                    ),
                  ),
                  textDirection: TextDirection.ltr,
                )..layout(maxWidth: thumb.width);
                text.paint(canvas, Offset(column + 6, row + thumb.height + 5));
                text.dispose();
              }
            }
            final picture = recorder.endRecording();
            final image = await picture.toImage(width, height);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            final filename =
                '${preset.name}-${size.width.toInt()}x${size.height.toInt()}.png';
            await File('${output.path}/$filename')
                .writeAsBytes(png!.buffer.asUint8List());
            image.dispose();
            picture.dispose();
            records.add({
              'preset': contract.key,
              'viewport': [size.width, size.height],
              'sheet': filename,
              'particles': contract.particles,
              'rig': contract.rigVersion,
              'skin': contract.skin.name,
              'sourceRevision': contract.sourceRevision,
              'provenance': contract.provenance,
              'seeds': {
                'weather': contract.seeds.weather,
                'host': contract.seeds.host,
                'overlay': contract.seeds.overlay,
              },
              'palette': contract.palette,
              'roles': {
                for (final t in contract.timelines.values)
                  t.role.name: t.seconds,
              },
              'runtimeMediaBytesAdded': 0,
              'validationErrors': contract.validate(),
            });
          }
        } finally {
          artwork.dispose();
        }
        expect(artwork.imageCount, 0);
      }
      await File('${output.path}/manifest.json').writeAsString(
        '${const JsonEncoder.withIndent('  ').convert({'contractVersion': 1, 'scope': 'RUFFLE-ME-M8-04', 'reviewOnly': true, 'guides': 'Gold rectangles: advisory quiet regions; circle: responsive host anchor. Not app controls.', 'records': records})}\n',
      );
    });
  });
}
