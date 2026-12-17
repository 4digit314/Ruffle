// Isolated #45 review renderer; not wired into the production catalogue.
import 'dart:math' as math;
import 'dart:ui' as ui;

/// Coordinates are authored against a 1600x1000 scene, with no aspect distortion.
/// Host feet remain planted. Only overlapping shoulder/elbow textures articulate.
void paintHostReview(
  ui.Canvas c,
  ui.Size size,
  ui.Image scene,
  ui.Image atlas,
  String option,
  double seconds, {
  bool reducedMotion = false,
}) {
  c.drawColor(const ui.Color(0xffeee9df), ui.BlendMode.src);
  final scale = size.height / 1000;
  // Reframe portrait around the host instead of shrinking the whole wide scene.
  final left = size.width / size.height < 1.4
      ? size.width * .64 - 1100 * scale
      : (size.width - 1600 * scale) / 2;
  c.save();
  c.translate(left, 0);
  c.scale(scale);
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
  c.drawImageRect(
    scene,
    ui.Rect.fromLTWH(0, 0, scene.width.toDouble(), scene.height.toDouble()),
    const ui.Rect.fromLTWH(0, 0, 1600, 1000),
    paint,
  );
  // Foreground feet y=850; illustrated door feet y=620, head y=385.
  // Shared horizon ~500 implies a low camera (~1.05m). Host 600px / door235px
  // is consistent with a nearer 1.8m host and a 2.1m midground doorway.
  c.drawOval(
    const ui.Rect.fromLTWH(1000, 835, 230, 25),
    ui.Paint()..color = const ui.Color(0x302a2633),
  );
  c.save();
  c.translate(795, 238);
  c.scale(.61); // Art head y~15, feet y~1005: 604px, 60% of scene height.
  final shoulderX = option == '02' ? 397.0 : 421.0;
  const shoulderY = 239.0;
  final t = reducedMotion ? 0.0 : seconds;
  // Gentle 4-second greeting cycle: upper arm rests steady, elbow waves.
  final angle = .32 + .035 * math.sin(t * math.pi / 2);
  c.save();
  c.translate(shoulderX, shoulderY);
  c.rotate(angle);
  c.scale(.82);
  final upper = option == '02'
      ? const ui.Rect.fromLTRB(885, 195, 1035, 490)
      : const ui.Rect.fromLTRB(935, 195, 1085, 470);
  c.drawImageRect(
    atlas,
    upper,
    ui.Rect.fromLTWH(-65, -30, upper.width, upper.height),
    paint,
  );
  c.restore();
  // Elbow location derives from the upper-arm transform, not independent bob.
  final elbow = ui.Offset(
    shoulderX - math.sin(angle) * 184,
    shoulderY + math.cos(angle) * 184,
  );
  c.save();
  c.translate(elbow.dx, elbow.dy);
  c.rotate(-.16 + .16 * math.sin(t * math.pi * 1.5));
  c.scale(.58);
  c.drawImageRect(
    atlas,
    const ui.Rect.fromLTRB(1150, 65, 1380, 505),
    const ui.Rect.fromLTWH(-80, -400, 230, 440),
    paint,
  );
  c.restore();
  // Torso is drawn last to cover the shoulder socket and hide the seam.
  final body = option == '02'
      ? const ui.Rect.fromLTRB(350, 0, 705, 1024)
      : const ui.Rect.fromLTRB(380, 0, 710, 1024);
  c.drawImageRect(atlas, body, body, paint);
  c.restore();
  c.restore();
  // Screen-space overlay stays readable after portrait camera reframing.
  final panel = ui.Rect.fromLTWH(20, size.height - 100, size.width - 40, 85);
  c.drawRRect(
    ui.RRect.fromRectAndRadius(panel, const ui.Radius.circular(12)),
    ui.Paint()..color = const ui.Color(0xeef8f5ee),
  );
  final p =
      ui.ParagraphBuilder(ui.ParagraphStyle(fontFamily: 'Review', fontSize: 20))
        ..pushStyle(ui.TextStyle(color: const ui.Color(0xff24313f)))
        ..addText(
          'HOST REVIEW / OPTION $option\nGreeting · foreground scale 60% · reserved controls',
        );
  final paragraph = p.build()
    ..layout(ui.ParagraphConstraints(width: size.width - 80));
  c.drawParagraph(paragraph, ui.Offset(40, size.height - 90));
  paragraph.dispose();
}
