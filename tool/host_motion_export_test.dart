import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_motion_review.dart';

void main() {
  test('pose timing is deterministic and reduced range is finite', () {
    expect(reviewPoseIndex(ReviewAction.walk, 0), 0);
    expect(reviewPoseIndex(ReviewAction.walk, .5), 3);
    expect(reviewPoseIndex(ReviewAction.gift, 0), 0);
    expect(reviewPoseIndex(ReviewAction.gift, 1.5), 1);
    expect(reviewPoseIndex(ReviewAction.gift, 3), 2);
  });
  testWidgets('export all corrected poses, orientations and static pairs', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final font =
          Platform.environment['RUFFLE_REVIEW_FONT'] ??
          (Platform.isWindows ? 'C:/Windows/Fonts/segoeui.ttf' : null);
      if (font != null) {
        await (FontLoader('Review')..addFont(
              Future.value(
                ByteData.sublistView(await File(font).readAsBytes()),
              ),
            ))
            .load();
      }
      Future<ui.Image> load(String path) async {
        final codec = await ui.instantiateImageCodec(
          await File(path).readAsBytes(),
        );
        final frame = await codec.getNextFrame();
        codec.dispose();
        return frame.image;
      }

      const root = 'Research/Art/M8/Host/Fidelity-review-v3';
      final scene = await load(
        'Research/Art/M8/Host/Fidelity-review-v2/scene.png',
      );
      final out = Directory('build/host-fidelity-v3-corrected')
        ..createSync(recursive: true);
      for (final option in ['01', '02', '04']) {
        for (final action in ReviewAction.values) {
          final name = '$option-${action.name}';
          final image = await load('$root/${action.name}-$option.png');
          final atlas = await ReviewAtlas.inspect(image, action);
          expect(atlas.poses.length, action == ReviewAction.walk ? 6 : 3);
          final heights = atlas.poses.map((p) => p.source.height);
          // Reject accidental reference-card/portrait or wildly inconsistent poses.
          expect(
            heights.reduce((a, b) => a < b ? a : b) / atlas.height,
            greaterThan(.93),
          );
          Future<List<int>> save(
            String suffix,
            ui.Size size,
            double t, {
            bool reduced = false,
            bool detail = false,
            bool face = false,
          }) async {
            final r = ui.PictureRecorder();
            paintMotionReview(
              ui.Canvas(r),
              size,
              scene,
              atlas,
              option,
              action,
              t,
              reducedMotion: reduced,
              detail: detail,
              face: face,
            );
            final pic = r.endRecording();
            final im = await pic.toImage(
              size.width.toInt(),
              size.height.toInt(),
            );
            final data = (await im.toByteData(format: ui.ImageByteFormat.png))!
                .buffer
                .asUint8List();
            await File('${out.path}/$name$suffix.png').writeAsBytes(data);
            im.dispose();
            pic.dispose();
            return data;
          }

          for (var f = 0; f < 24; f++) {
            await save(
              '-${f.toString().padLeft(3, '0')}',
              const ui.Size(1280, 800),
              f / 6,
            );
          }
          await save('', const ui.Size(1600, 1000), 1.5);
          await save('-portrait', const ui.Size(800, 1280), 1.5);
          await save('-detail', const ui.Size(1000, 900), 1.5, detail: true);
          await save('-face', const ui.Size(600, 650), 1.5, face: true);
          for (var i = 0; i < atlas.poses.length; i++) {
            final t = action == ReviewAction.walk ? i / 6 : i * 1.3;
            final rect = reviewPoseRect(atlas, i, 1000, 900, 750);
            expect(rect.bottom, 900);
            expect(rect.top, greaterThanOrEqualTo(149.9));
            expect(rect.left, greaterThan(600));
            expect(rect.right, lessThan(1400));
            await save('-pose-$i', const ui.Size(1000, 900), t, detail: true);
          }
          expect(
            await save('-static-a', const ui.Size(700, 500), 0, reduced: true),
            await save('-static-b', const ui.Size(700, 500), 3, reduced: true),
          );
          expect(
            await File('${out.path}/$name-000.png').readAsBytes(),
            isNot(await File('${out.path}/$name-009.png').readAsBytes()),
          );
          image.dispose();
        }
      }
      scene.dispose();
    });
  });
}
