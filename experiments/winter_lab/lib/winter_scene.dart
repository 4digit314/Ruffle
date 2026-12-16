import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

class SnowParticle {
  SnowParticle(Map<String, dynamic> json)
    : x = (json['x'] as num).toDouble(),
      y = (json['y'] as num).toDouble(),
      radius = (json['r'] as num).toDouble(),
      cycles = json['cycles'] as int,
      drift = (json['drift'] as num).toDouble(),
      phase = (json['phase'] as num).toDouble();

  final double x, y, radius, drift, phase;
  final int cycles;

  Offset position(double seconds, WinterScene scene) => Offset(
    x + drift * math.sin(2 * math.pi * (seconds / scene.seconds + phase)),
    (y + seconds / scene.seconds * cycles * (scene.height + 24)) %
            (scene.height + 24) -
        12,
  );
}

double lightAlpha(double seconds) =>
    0.55 + 0.45 * math.pow(math.sin(math.pi * seconds / 5), 2);

Color sceneColor(String hex) =>
    Color(int.parse('ff${hex.substring(1)}', radix: 16));

class WinterScene {
  WinterScene.fromJson(String text)
    : json = jsonDecode(text) as Map<String, dynamic> {
    snow = (json['snow'] as List)
        .map((p) => SnowParticle(p as Map<String, dynamic>))
        .toList(growable: false);
  }

  final Map<String, dynamic> json;
  late final List<SnowParticle> snow;
  double get width => (json['width'] as num).toDouble();
  double get height => (json['height'] as num).toDouble();
  int get fps => json['fps'] as int;
  int get seconds => json['seconds'] as int;

  ui.Picture recordScenery() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final bounds = Rect.fromLTWH(0, 0, width, height);
    final sky = json['sky'] as List;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, height), [
          sceneColor(sky[0] as String),
          sceneColor(sky[1] as String),
        ]),
    );
    for (final raw in json['shapes'] as List) {
      final shape = raw as Map<String, dynamic>;
      final paint = Paint()..color = sceneColor(shape['color'] as String);
      double n(String key) => (shape[key] as num).toDouble();
      switch (shape['kind']) {
        case 'polygon':
          final points = shape['points'] as List;
          final path = Path();
          for (var i = 0; i < points.length; i++) {
            final p = points[i] as List;
            final x = (p[0] as num).toDouble();
            final y = (p[1] as num).toDouble();
            if (i == 0) {
              path.moveTo(x, y);
            } else {
              path.lineTo(x, y);
            }
          }
          canvas.drawPath(path..close(), paint);
        case 'circle':
          canvas.drawCircle(Offset(n('x'), n('y')), n('r'), paint);
        case 'rect':
          canvas.drawRect(Rect.fromLTWH(n('x'), n('y'), n('w'), n('h')), paint);
      }
    }
    return recorder.endRecording();
  }
}

class WinterPainter extends CustomPainter {
  WinterPainter(this.scene, this.scenery, this.frame) : super(repaint: frame);

  final WinterScene scene;
  final ui.Picture scenery;
  final ValueListenable<int> frame;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.max(
      size.width / scene.width,
      size.height / scene.height,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - scene.width * scale) / 2,
      (size.height - scene.height * scale) / 2,
    );
    canvas.scale(scale);
    canvas.drawPicture(scenery);
    final seconds = frame.value / scene.fps;
    final light = Paint()
      ..color = const Color(0xffffdb8c).withValues(alpha: lightAlpha(seconds));
    for (final p in scene.json['lights'] as List) {
      canvas.drawCircle(
        Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
        (p['r'] as num).toDouble(),
        light,
      );
    }
    final snow = Paint()
      ..color = const Color(0xfff3f8fc).withValues(alpha: 0.82);
    for (final p in scene.snow) {
      canvas.drawCircle(p.position(seconds, scene), p.radius, snow);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant WinterPainter oldDelegate) =>
      oldDelegate.scene != scene || oldDelegate.frame != frame;
}
