import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/host_motion.dart';
import '../application/scene_contract.dart';
import '../application/winter_scene_contract.dart';

/// Original jointed artwork: parts include overlap beyond their pivots.
/// One selected skin is recorded once; its native pictures are explicitly freed.
final class HostArtwork {
  HostArtwork(this.skin) {
    for (final view in HostView.values) {
      for (final expression in HostExpression.values) {
        parts['head-${view.name}-${expression.name}'] = _record(
          (c) => _head(c, view, expression),
        );
      }
    }
    parts['torso'] = _record(_torso);
    parts['torsoBack'] = _record((c) => _torso(c, rear: true));
    parts['upperArm'] = _record((c) => _limb(c, 35, 13));
    parts['forearm'] = _record((c) => _limb(c, 32, 11));
    parts['thigh'] = _record((c) => _limb(c, 43, 16));
    parts['shin'] = _record((c) => _limb(c, 42, 13));
    parts['hand'] = _record(_hand);
    parts['shoe'] = _record(_shoe);
    parts['gift'] = _record(_gift);
  }
  final HostSkin skin;
  final parts = <String, ui.Picture>{};
  final images = <String, ui.Image>{};
  final _imageRects = <String, Rect>{};
  final _texturePaint = Paint()..filterQuality = FilterQuality.low;
  final shadowPaint = Paint()..color = const Color(0x22213649);
  static const _headKeys = [
    'head-front-neutral',
    'head-front-smile',
    'head-front-speaking',
    'head-threeQuarter-neutral',
    'head-threeQuarter-smile',
    'head-threeQuarter-speaking',
    'head-profile-neutral',
    'head-profile-smile',
    'head-profile-speaking',
    'head-back-neutral',
    'head-back-smile',
    'head-back-speaking',
  ];
  bool _disposed = false;
  bool cacheFailed = false;
  Rect _bounds(String key) => key.startsWith('head-')
      ? const Rect.fromLTWH(-30, -160, 65, 85)
      : key.startsWith('torso')
      ? const Rect.fromLTWH(-33, -93, 66, 91)
      : switch (key) {
          'upperArm' => const Rect.fromLTWH(-10, -7, 20, 49),
          'forearm' => const Rect.fromLTWH(-9, -7, 18, 46),
          'thigh' => const Rect.fromLTWH(-11, -7, 22, 60),
          'shin' => const Rect.fromLTWH(-10, -7, 20, 58),
          'hand' => const Rect.fromLTWH(-9, -5, 18, 24),
          'shoe' => const Rect.fromLTWH(-11, -5, 33, 18),
          _ => const Rect.fromLTWH(-18, -6, 36, 33),
        };

  /// Rasterise authored paths once, then draw only fixed textures in motion.
  /// This avoids repeatedly feeding transformed vector/gradient pictures to
  /// the GPU's caches. At 3x the selected skin is under 4 MiB decoded RGBA.
  Future<void> prepare() async {
    try {
      for (final key in parts.keys.toList()) {
        if (_disposed) return;
        final bounds = _bounds(key);
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)
          ..scale(3)
          ..translate(-bounds.left, -bounds.top);
        canvas.drawPicture(parts[key]!);
        final picture = recorder.endRecording();
        late ui.Image image;
        try {
          image = await picture.toImage(
            (bounds.width * 3).ceil(),
            (bounds.height * 3).ceil(),
          );
        } finally {
          picture.dispose();
        }
        if (_disposed) {
          image.dispose();
          return;
        }
        images[key] = image;
        _imageRects[key] = Rect.fromLTWH(
          0,
          0,
          image.width.toDouble(),
          image.height.toDouble(),
        );
      }
      for (final picture in parts.values) {
        picture.dispose();
      }
      parts.clear();
    } catch (_) {
      cacheFailed = true;
    }
  }

  void _drawPart(Canvas canvas, String key) {
    final image = images[key];
    if (image != null) {
      canvas.drawImageRect(
        image,
        _imageRects[key]!,
        _bounds(key),
        _texturePaint,
      );
    } else {
      canvas.drawPicture(parts[key]!);
    }
  }

  static const ink = Color(0xff242832), cloth = Color(0xff161a23);
  Color get lineColor =>
      skin == HostSkin.pencilWash ? const Color(0xff655c61) : ink;
  ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  void _path(Canvas c, Path p, Color fill, {double width = .8}) {
    c.drawPath(p, Paint()..color = fill);
    if (skin != HostSkin.penInk) {
      final bounds = p.getBounds();
      c.drawPath(
        p,
        Paint()
          ..shader = ui.Gradient.linear(
            bounds.topLeft,
            bounds.bottomRight,
            [
              Colors.white.withValues(alpha: .12),
              fill.withValues(alpha: .04),
              ink.withValues(alpha: .12),
            ],
            const [0, .5, 1],
          ),
      );
      c.save();
      c.clipPath(p);
      for (var i = 0; i < 18; i++) {
        final x = bounds.left + ((i * 37) % 101) / 101 * bounds.width;
        final y = bounds.top + ((i * 61) % 103) / 103 * bounds.height;
        c.drawLine(
          Offset(x, y),
          Offset(x + 3, y - .8),
          Paint()
            ..color = lineColor.withValues(alpha: .07)
            ..strokeWidth = .45,
        );
      }
      c.restore();
    }
    c.drawPath(
      p,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
    if (skin == HostSkin.pencilWash) {
      c.save();
      c.translate(.35, -.25);
      c.drawPath(
        p,
        Paint()
          ..color = lineColor.withValues(alpha: .22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .45,
      );
      c.restore();
    }
  }

  void _stroke(
    Canvas c,
    List<Offset> points, {
    Color? color,
    double width = .7,
  }) {
    c.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = color ?? lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void _limb(Canvas c, double length, double width) {
    _path(
      c,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-width / 2, -5, width, length + 10),
          const Radius.circular(4),
        ),
      ),
      cloth,
    );
    _stroke(c, [
      Offset(-width / 2 + 2, 4),
      Offset(-width / 2 + 2, length - 3),
    ], color: const Color(0xff41424a));
    if (skin == HostSkin.penInk) {
      for (var y = 5.0; y < length; y += 5) {
        _stroke(
          c,
          [Offset(width / 2 - 5, y), Offset(width / 2 - 1, y + 3)],
          color: const Color(0xff79757c),
          width: .4,
        );
      }
    }
  }

  void _torso(Canvas c, {bool rear = false}) {
    _path(
      c,
      Path()
        ..moveTo(-28, -81)
        ..quadraticBezierTo(0, -91, 28, -81)
        ..lineTo(24, -10)
        ..quadraticBezierTo(0, -5, -24, -10)
        ..close(),
      cloth,
    );
    if (rear) {
      _stroke(c, const [
        Offset(0, -82),
        Offset(0, -12),
      ], color: const Color(0xff55515a));
      _stroke(c, const [
        Offset(-24, -75),
        Offset(0, -79),
        Offset(24, -75),
      ], color: const Color(0xff55515a));
      return;
    }
    _path(
      c,
      Path()..addPolygon(const [
        Offset(-15, -84),
        Offset(15, -84),
        Offset(3, -31),
        Offset(-3, -31),
      ], true),
      const Color(0xfff4eee0),
      width: .5,
    );
    _path(
      c,
      Path()..addPolygon(const [
        Offset(-19, -83),
        Offset(-8, -86),
        Offset(0, -38),
        Offset(-22, -67),
        Offset(-14, -68),
      ], true),
      const Color(0xff34323a),
      width: .55,
    );
    _path(
      c,
      Path()..addPolygon(const [
        Offset(19, -83),
        Offset(8, -86),
        Offset(0, -38),
        Offset(22, -67),
        Offset(14, -68),
      ], true),
      const Color(0xff3e3940),
      width: .55,
    );
    _path(
      c,
      Path()..addPolygon(const [
        Offset(-10, -81),
        Offset(0, -78),
        Offset(10, -81),
        Offset(10, -72),
        Offset(0, -76),
        Offset(-10, -72),
      ], true),
      cloth,
      width: .5,
    );
    _path(
      c,
      Path()..addPolygon(const [
        Offset(13, -63),
        Offset(22, -64),
        Offset(22, -59),
        Offset(13, -59),
      ], true),
      const Color(0xfff6f0dc),
      width: .35,
    );
    for (final y in [-65.0, -55.0, -45.0]) {
      c.drawCircle(Offset(0, y), .8, Paint()..color = ink);
    }
    _stroke(c, const [
      Offset(0, -31),
      Offset(0, -12),
    ], color: const Color(0xff55515a));
    c.drawCircle(
      const Offset(3, -25),
      1.2,
      Paint()..color = const Color(0xffaaa3a0),
    );
  }

  void _head(Canvas c, HostView view, HostExpression expression) {
    final profile = view == HostView.profile;
    final rear = view == HostView.back;
    c.save();
    if (skin == HostSkin.penInk) c.scale(1.07, 1.02);
    _path(
      c,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-7, -95, 14, 12),
          const Radius.circular(3),
        ),
      ),
      const Color(0xffc7a28b),
    );
    final face = Path()
      ..moveTo(-18, -124)
      ..quadraticBezierTo(-19, -147, 1, -148)
      ..quadraticBezierTo(20, -148, 21, -127)
      ..lineTo(profile ? 27 : 20, -117)
      ..quadraticBezierTo(18, -97, 2, -94)
      ..quadraticBezierTo(-14, -96, -17, -112)
      ..close();
    _path(
      c,
      face,
      rear ? const Color(0xffa4a4a1) : const Color(0xffd5b39a),
      width: .7,
    );
    if (!rear) {
      c.drawOval(
        const Rect.fromLTWH(7, -125, 11, 22),
        Paint()..color = const Color(0x20a77462),
      );
      _path(
        c,
        Path()..addOval(const Rect.fromLTWH(-21, -122, 5, 12)),
        const Color(0xffcda58d),
        width: .45,
      );
    }
    final hair = Path()
      ..moveTo(-19, -115)
      ..quadraticBezierTo(-27, -147, -9, -151)
      ..quadraticBezierTo(8, -157, 21, -142)
      ..lineTo(22, -124)
      ..lineTo(15, -134)
      ..quadraticBezierTo(5, -131, -9, -135)
      ..lineTo(-17, -119)
      ..close();
    _path(c, hair, const Color(0xffb5b6b3), width: .6);
    for (var i = 0; i < 11; i++) {
      final x = -17 + i * 3.1;
      c.drawPath(
        Path()
          ..moveTo(x, -138)
          ..quadraticBezierTo(x + 2, -150, x + 9, -142),
        Paint()
          ..color = (i.isEven
              ? const Color(0xffeeeeea)
              : const Color(0xff777b7b))
          ..style = PaintingStyle.stroke
          ..strokeWidth = .5,
      );
    }
    if (!rear) {
      final eyeX = profile ? 6.0 : -8.0;
      _stroke(c, [
        Offset(eyeX - 5, -123),
        Offset(eyeX, -125),
        Offset(eyeX + 5, -124),
      ], width: 1.2);
      if (!profile) {
        _stroke(c, const [
          Offset(6, -124),
          Offset(12, -125),
          Offset(17, -123),
        ], width: 1.1);
      }
      c.drawOval(
        Rect.fromLTWH(eyeX - 6, -123, 12, 10),
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8,
      );
      if (!profile) {
        c.drawOval(
          const Rect.fromLTWH(5, -123, 13, 10),
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8,
        );
      }
      _stroke(
        c,
        profile
            ? const [Offset(-13, -121), Offset(0, -120)]
            : const [Offset(-2, -119), Offset(5, -119)],
      );
      c.drawCircle(Offset(eyeX + 1, -118), .9, Paint()..color = ink);
      if (!profile) {
        c.drawCircle(const Offset(12, -118), .9, Paint()..color = ink);
      }
      _stroke(
        c,
        profile
            ? const [Offset(17, -124), Offset(26, -112), Offset(18, -112)]
            : const [Offset(4, -119), Offset(2, -110), Offset(7, -109)],
        color: const Color(0xff936f62),
        width: .65,
      );
      if (expression == HostExpression.speaking) {
        c.drawOval(
          Rect.fromLTWH(profile ? 13 : 0, -105, 6, 5),
          Paint()..color = lineColor,
        );
      } else if (expression == HostExpression.smile) {
        c.drawPath(
          Path()
            ..moveTo(profile ? 10 : -6, -105)
            ..quadraticBezierTo(4, -98, profile ? 19 : 12, -105),
          Paint()
            ..color = lineColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = .7,
        );
      } else {
        _stroke(
          c,
          profile
              ? const [Offset(13, -103), Offset(19, -104)]
              : const [Offset(-5, -103), Offset(2, -104), Offset(10, -103)],
          width: .7,
        );
      }
      _stroke(
        c,
        const [Offset(-2, -100), Offset(7, -100)],
        color: const Color(0xffb08375),
        width: .45,
      );
      if (skin == HostSkin.penInk) {
        for (var i = 0; i < 5; i++) {
          _stroke(
            c,
            [Offset(-12 + i * 2, -108), Offset(-10 + i * 2, -105)],
            color: const Color(0xffac8370),
            width: .35,
          );
        }
      }
    }
    c.restore();
  }

  void _hand(Canvas c) {
    _path(
      c,
      Path()
        ..moveTo(-4, -2)
        ..lineTo(-5, 5)
        ..lineTo(-7, 9)
        ..quadraticBezierTo(-7, 12, -4, 10)
        ..lineTo(-3, 15)
        ..quadraticBezierTo(0, 18, 4, 14)
        ..lineTo(5, 6)
        ..lineTo(4, -2)
        ..close(),
      const Color(0xffd5b39a),
      width: .55,
    );
    for (var x = -2.0; x <= 2; x += 2) {
      _stroke(
        c,
        [Offset(x, 8), Offset(x, 14)],
        color: const Color(0xff9f7e70),
        width: .35,
      );
    }
    c.drawRect(
      const Rect.fromLTWH(-5, -3, 10, 5),
      Paint()..color = const Color(0xfff3eedf),
    );
    c.drawCircle(
      const Offset(4, -1),
      .8,
      Paint()..color = const Color(0xffbdb8b1),
    );
  }

  void _shoe(Canvas c) {
    _path(
      c,
      Path()
        ..moveTo(-7, -3)
        ..lineTo(7, -3)
        ..quadraticBezierTo(10, 0, 17, 3)
        ..quadraticBezierTo(20, 9, 10, 10)
        ..lineTo(-8, 10)
        ..close(),
      const Color(0xff10151c),
      width: .6,
    );
    _stroke(
      c,
      const [Offset(-5, 7), Offset(12, 7)],
      color: const Color(0xff777377),
      width: .5,
    );
    _stroke(
      c,
      const [Offset(2, 0), Offset(8, 3)],
      color: const Color(0xffaaa4a0),
      width: .5,
    );
  }

  void _gift(Canvas c) {
    _path(
      c,
      Path()..addRect(const Rect.fromLTWH(-15, 0, 30, 24)),
      const Color(0xffa64449),
      width: .7,
    );
    c.drawRect(
      const Rect.fromLTWH(-2, 0, 4, 24),
      Paint()..color = const Color(0xffe6ca8e),
    );
    c.drawRect(
      const Rect.fromLTWH(-15, 5, 30, 3),
      Paint()..color = const Color(0xffe6ca8e),
    );
    for (final x in [-5.0, 5.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(x, -1), width: 10, height: 6),
        Paint()
          ..color = const Color(0xffe6ca8e)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  void draw(Canvas c, HostPose pose) {
    assert(!_disposed);
    c.save();
    if (pose.view == HostView.profile) c.scale(.72, 1);
    if (pose.view == HostView.threeQuarter) c.scale(.94, 1);
    c.translate(pose.x, pose.bob);
    c.rotate(pose.lean);
    // Pivot coordinates: hip(-/+10,-10), knee +43; shoulder(-/+26,-78), elbow +35.
    void chain(
      double x,
      double y,
      double upper,
      double lower,
      String a,
      String b,
      double length, {
      bool hand = false,
    }) {
      c.save();
      c.translate(x, y);
      c.rotate(upper);
      _drawPart(c, a);
      c.translate(0, length);
      c.rotate(lower);
      _drawPart(c, b);
      c.translate(0, hand ? 32 : 42);
      _drawPart(c, hand ? 'hand' : 'shoe');
      if (hand && x > 0 && pose.holdingGift) {
        c.translate(0, 8);
        _drawPart(c, 'gift');
      }
      c.restore();
    }

    chain(-10, -10, pose.leftHip, pose.leftKnee, 'thigh', 'shin', 43);
    chain(10, -10, pose.rightHip, pose.rightKnee, 'thigh', 'shin', 43);
    chain(
      -26,
      -78,
      pose.leftShoulder,
      pose.leftElbow,
      'upperArm',
      'forearm',
      35,
      hand: true,
    );
    _drawPart(c, pose.view == HostView.back ? 'torsoBack' : 'torso');
    chain(
      26,
      -78,
      pose.rightShoulder,
      pose.rightElbow,
      'upperArm',
      'forearm',
      35,
      hand: true,
    );
    _drawPart(
      c,
      _headKeys[pose.view.index * HostExpression.values.length +
          pose.expression.index],
    );
    c.restore();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final p in parts.values) {
      p.dispose();
    }
    parts.clear();
    for (final image in images.values) {
      image.dispose();
    }
    images.clear();
    _imageRects.clear();
  }

  int get pictureCount => parts.length;
  int get imageCount => images.length;
  int get decodedBytes => images.values.fold(
    0,
    (total, image) => total + image.width * image.height * 4,
  );
}

/// Fits the complete rig, including a raised hand, in a responsive safe region.
void paintHost(
  Canvas canvas,
  Size viewport,
  HostArtwork artwork,
  HostPose pose, {
  SceneGeometry? geometry,
}) {
  final scale = math.min(viewport.width, viewport.height) / 1050;
  canvas.save();
  final layout = geometry ?? winterGeometry;
  final anchor = layout.project(layout.anchors[SceneAnchor.host]!, viewport);
  canvas.translate(anchor.dx, anchor.dy);
  canvas.scale(scale);
  canvas.drawOval(const Rect.fromLTWH(-33, 82, 75, 8), artwork.shadowPaint);
  if (pose.opacity < .999) {
    canvas.saveLayer(
      const Rect.fromLTWH(-110, -170, 240, 280),
      Paint()..color = Colors.white.withValues(alpha: pose.opacity),
    );
  }
  artwork.draw(canvas, pose);
  if (pose.opacity < .999) canvas.restore();
  canvas.restore();
}
