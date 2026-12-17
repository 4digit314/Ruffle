// Isolated #45 anatomy/identity study; not the production host rig.
import 'dart:math' as math;
import 'dart:ui' as ui;

enum ReviewAction { walk, gift }

class ReviewPose {
  const ReviewPose(this.source, this.headX);
  final ui.Rect source;
  final double headX;
}

/// One complete drawing per pose: no independently scaled limb segments.
class ReviewAtlas {
  const ReviewAtlas(this.image, this.poses, this.height);
  final ui.Image image;
  final List<ReviewPose> poses;
  final double height;

  static Future<ReviewAtlas> inspect(
    ui.Image image,
    ReviewAction action,
  ) async {
    final rows = action == ReviewAction.walk ? 2 : 1;
    final cellW = image.width ~/ 3, cellH = image.height ~/ rows;
    final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final poses = <ReviewPose>[];
    double maxHeight = 0;
    for (var index = 0; index < rows * 3; index++) {
      final x0 = (index % 3) * cellW, y0 = (index ~/ 3) * cellH;
      var minX = cellW, minY = cellH, maxX = -1, maxY = -1;
      for (var y = 0; y < cellH; y++) {
        for (var x = 0; x < cellW; x++) {
          if (rgba[((y0 + y) * image.width + x0 + x) * 4 + 3] < 128) {
            continue;
          }
          minX = math.min(minX, x);
          minY = math.min(minY, y);
          maxX = math.max(maxX, x);
          maxY = math.max(maxY, y);
        }
      }
      if (maxX < minX ||
          maxY < minY ||
          minX < 3 ||
          maxX > cellW - 4 ||
          minY < 3 ||
          maxY > cellH - 4) {
        throw StateError('Empty or clipped pose $index');
      }
      // Hair/face centre, rather than a changing stride's bounding-box centre.
      var sumX = 0.0, count = 0;
      for (var y = minY; y <= minY + (maxY - minY) * .14; y++) {
        for (var x = minX; x <= maxX; x++) {
          if (rgba[((y0 + y) * image.width + x0 + x) * 4 + 3] >= 128) {
            sumX += x0 + x;
            count++;
          }
        }
      }
      final source = ui.Rect.fromLTRB(
        (x0 + minX - 2).toDouble(),
        (y0 + minY - 2).toDouble(),
        (x0 + maxX + 3).toDouble(),
        (y0 + maxY + 3).toDouble(),
      );
      poses.add(ReviewPose(source, sumX / count));
      maxHeight = math.max(maxHeight, source.height);
    }
    return ReviewAtlas(image, List.unmodifiable(poses), maxHeight);
  }
}

int reviewPoseIndex(ReviewAction action, double seconds) {
  final t = seconds.clamp(0.0, 3.999);
  return action == ReviewAction.walk
      ? (t * 6).floor() % 6
      : (t < 1.25
            ? 0
            : t < 2.5
            ? 1
            : 2);
}

ui.Rect reviewPoseRect(
  ReviewAtlas atlas,
  int index,
  double headX,
  double baseline,
  double height,
) {
  final pose = atlas.poses[index], s = height / atlas.height;
  return ui.Rect.fromLTWH(
    headX - (pose.headX - pose.source.left) * s,
    baseline - pose.source.height * s,
    pose.source.width * s,
    pose.source.height * s,
  );
}

void paintMotionReview(
  ui.Canvas c,
  ui.Size size,
  ui.Image scene,
  ReviewAtlas atlas,
  String option,
  ReviewAction action,
  double seconds, {
  bool reducedMotion = false,
  bool detail = false,
  bool face = false,
}) {
  final t = reducedMotion ? 0.0 : seconds;
  final index = reviewPoseIndex(action, t);
  // Constant depth/size. Walk replay is explicit: no false seamless-loop claim.
  final headX = 1000.0 + (action == ReviewAction.walk ? 35 * t : 0);
  final stageScale = size.height / 1000;
  final left = size.width / size.height < 1.4
      ? size.width * .58 - headX * stageScale
      : (size.width - 1600 * stageScale) / 2;
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
  c.drawColor(const ui.Color(0xfff1ece3), ui.BlendMode.src);
  c.save();
  if (face || detail) {
    final height = face ? 3800.0 : 1500.0;
    final dest = reviewPoseRect(
      atlas,
      index,
      size.width * .5,
      height + 40,
      height,
    );
    c.drawImageRect(atlas.image, atlas.poses[index].source, dest, paint);
  } else {
    c.translate(left, 0);
    c.scale(stageScale);
    c.drawImageRect(
      scene,
      ui.Rect.fromLTWH(0, 0, scene.width.toDouble(), scene.height.toDouble()),
      const ui.Rect.fromLTWH(0, 0, 1600, 1000),
      paint,
    );
    c.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(headX + 10, 899),
        width: 270,
        height: 22,
      ),
      ui.Paint()
        ..color = const ui.Color(0x302a2633)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 7),
    );
    final dest = reviewPoseRect(atlas, index, headX, 900, 750);
    c.drawImageRect(atlas.image, atlas.poses[index].source, dest, paint);
  }
  c.restore();
  if (face) {
    return;
  }
  final paragraph =
      (ui.ParagraphBuilder(
              ui.ParagraphStyle(fontFamily: 'Review', fontSize: 19),
            )
            ..pushStyle(ui.TextStyle(color: const ui.Color(0xff24313f)))
            ..addText(
              'OPTION $option / ${action.name.toUpperCase()} / POSE STUDY\n'
              'Whole-body drawings · 75% host height · review candidate',
            ))
          .build()
        ..layout(ui.ParagraphConstraints(width: size.width - 70));
  c.drawRRect(
    ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(20, size.height - 82, size.width - 40, 65),
      const ui.Radius.circular(12),
    ),
    ui.Paint()..color = const ui.Color(0xeef8f5ee),
  );
  c.drawParagraph(paragraph, ui.Offset(35, size.height - 76));
  paragraph.dispose();
}
