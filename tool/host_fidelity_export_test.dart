import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_fidelity_review.dart';

void main() {
  testWidgets('export three faithful greeting samples and viewport checks', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final reviewFont =
          Platform.environment['RUFFLE_REVIEW_FONT'] ??
          (Platform.isWindows ? 'C:/Windows/Fonts/segoeui.ttf' : null);
      if (reviewFont != null) {
        final font = FontLoader('Review')
          ..addFont(
            Future.value(
              ByteData.sublistView(await File(reviewFont).readAsBytes()),
            ),
          );
        await font.load();
      }
      const root = 'Research/Art/M8/Host/Fidelity-review-v2';
      Future<ui.Image> load(String path) async {
        final codec = await ui.instantiateImageCodec(
          await File(path).readAsBytes(),
        );
        final frame = await codec.getNextFrame();
        codec.dispose();
        return frame.image;
      }

      final scene = await load('$root/scene.png');
      Future<void> save(
        String file,
        ui.Size size,
        ui.Image art,
        String option,
        double t, {
        bool reduced = false,
      }) async {
        final r = ui.PictureRecorder();
        paintHostReview(
          ui.Canvas(r),
          size,
          scene,
          art,
          option,
          t,
          reducedMotion: reduced,
        );
        final picture = r.endRecording();
        final im = await picture.toImage(
          size.width.toInt(),
          size.height.toInt(),
        );
        final data = await im.toByteData(format: ui.ImageByteFormat.png);
        await File(file).writeAsBytes(data!.buffer.asUint8List());
        im.dispose();
        picture.dispose();
      }

      final output = Directory('build/host-fidelity-v2')
        ..createSync(recursive: true);
      for (final option in ['01', '02', '04']) {
        final atlas = await load('$root/host-$option-atlas.png');
        expect(atlas.width, 1536);
        expect(atlas.height, 1024);
        for (var frame = 0; frame < 48; frame++) {
          await save(
            '${output.path}/$option-${frame.toString().padLeft(3, '0')}.png',
            const ui.Size(1280, 800),
            atlas,
            option,
            frame / 12,
          );
        }
        await save(
          '${output.path}/option-$option.png',
          const ui.Size(1600, 1000),
          atlas,
          option,
          0,
        );
        for (final size in [
          const ui.Size(800, 1280),
          const ui.Size(700, 500),
        ]) {
          await save(
            '${output.path}/$option-${size.width.toInt()}x${size.height.toInt()}.png',
            size,
            atlas,
            option,
            0,
          );
        }
        await save(
          '${output.path}/$option-still-a.png',
          const ui.Size(1280, 800),
          atlas,
          option,
          0,
          reduced: true,
        );
        await save(
          '${output.path}/$option-still-b.png',
          const ui.Size(1280, 800),
          atlas,
          option,
          3,
          reduced: true,
        );
        expect(
          await File('${output.path}/$option-still-a.png').readAsBytes(),
          await File('${output.path}/$option-still-b.png').readAsBytes(),
        );
        expect(
          await File('${output.path}/$option-000.png').readAsBytes(),
          isNot(await File('${output.path}/$option-012.png').readAsBytes()),
        );
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.drawColor(const ui.Color(0xffeee9df), ui.BlendMode.src);
        canvas.drawImageRect(
          atlas,
          const ui.Rect.fromLTRB(395, 0, 615, 220),
          const ui.Rect.fromLTWH(0, 0, 440, 440),
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
        final pic = recorder.endRecording();
        final face = await pic.toImage(440, 440);
        final bytes = await face.toByteData(format: ui.ImageByteFormat.png);
        await File('${output.path}/face-$option.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        face.dispose();
        pic.dispose();
        atlas.dispose();
      }
      scene.dispose();
    });
  });
}
