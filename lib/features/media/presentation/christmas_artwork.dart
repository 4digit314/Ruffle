import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/christmas_theme.dart';
import '../application/scene_contract.dart';
import '../application/winter_theme.dart';
import 'host_rig.dart';

const _ink = ChristmasColors.ink;
const _paper = ChristmasColors.paper;
const _red = ChristmasColors.red;
const _gold = ChristmasColors.gold;
const _pine = ChristmasColors.pine;

/// Original Ruffle paths. Three cached scenery pictures plus three cut-outs;
/// resize replaces scenery, not a growing cache of viewport/frame snapshots.
final class ChristmasArtwork {
  ChristmasArtwork() {
    _santa = _record(_drawSanta);
    _deer = _record(_drawDeer);
    _sleigh = _record(_drawSleigh);
  }
  final host = HostArtwork(christmasContent[ChristmasPreset.tree]!.skin);
  late final ui.Picture _santa, _deer, _sleigh;
  final _scenery = <ChristmasPreset, ui.Picture>{};
  final _effectPaint = Paint();
  final _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  Size? _size;
  ChristmasTimeOfDay? _lighting;
  bool _disposed = false;
  int sceneryBuilds = 0;
  int get pictureCount => _scenery.length + (_disposed ? 0 : 3);
  int get approximatePictureBytes => _disposed
      ? 0
      : [
          ..._scenery.values,
          _santa,
          _deer,
          _sleigh,
        ].fold(0, (total, picture) => total + picture.approximateBytesUsed);
  Future<void> prepare() => host.prepare();

  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  void _prepareSize(Size size, ChristmasTimeOfDay lighting) {
    assert(!_disposed);
    if (_size == size && _lighting == lighting) return;
    for (final picture in _scenery.values) {
      picture.dispose();
    }
    _scenery.clear();
    _size = size;
    _lighting = lighting;
    for (final scene in [
      ChristmasPreset.tree,
      ChristmasPreset.journey,
      ChristmasPreset.village,
    ]) {
      _scenery[scene] = _record((c) => _background(c, size, scene, lighting));
      sceneryBuilds++;
    }
  }

  /// Complete background/actors, with the approved host drawn exactly once last.
  void paint(
    Canvas canvas,
    Size size,
    ChristmasPreset preset,
    SceneRole role,
    double seconds,
    List<WinterFlake> snow, {
    double? ambientSeconds,
    ChristmasTimeOfDay timeOfDay = ChristmasTimeOfDay.lateEvening,
  }) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final worldTime = ambientSeconds ?? seconds;
    _prepareSize(size, timeOfDay);
    if (role == SceneRole.poster && preset == ChristmasPreset.montage) {
      // One festive collage, with a large tree, village and the sleigh team.
      // The base host is still drawn exactly once, at its normal scene scale.
      _paintScene(canvas, size, ChristmasPreset.village, 0);
      _at(canvas, size, .14, .77, 2.1, (c) => _tree(c));
      _at(canvas, size, .30, .83, .8, (c) => _gifts(c));
      _vehicle(
        canvas,
        size,
        Offset(size.width * .32, size.height * .20),
        1,
        34,
      );
      _paintWeather(canvas, size, ChristmasPreset.village, 0, snow);
    } else {
      final story = christmasMoment(
        preset,
        role == SceneRole.poster ? 0 : worldTime,
      );
      final sceneSeconds =
          role == SceneRole.poster && preset == ChristmasPreset.journey
          ? 34.0
          : story.seconds;
      _paintScene(canvas, size, story.scene, sceneSeconds);
      final weatherSeconds = role == SceneRole.poster ? 0.0 : worldTime;
      _paintWeather(canvas, size, story.scene, weatherSeconds, snow);
      if (story.next != null) {
        // Two bounded cached scene layers only during the two-second dissolve.
        canvas.saveLayer(
          Offset.zero & size,
          _effectPaint..color = Color.fromRGBO(255, 255, 255, story.blend),
        );
        _paintScene(canvas, size, story.next!, 0);
        _paintWeather(canvas, size, story.next!, weatherSeconds, snow);
        canvas.restore();
      }
    }
    paintHost(
      canvas,
      size,
      host,
      christmasPose(preset, role, seconds),
      geometry: christmasContent[preset]!.geometry,
    );
    if (role == SceneRole.celebration) {
      final progress = (seconds / 3).clamp(0.0, 1.0);
      _linePaint.color = const Color(_gold);
      for (var i = 0; i < 12; i++) {
        final x = size.width * (.72 + (i % 6) * .035);
        final y =
            size.height *
            (.65 - .09 * math.sin(progress * math.pi) + (i ~/ 6) * .03);
        canvas.drawLine(Offset(x, y), Offset(x + 4, y + 6), _linePaint);
      }
    }
    canvas.restore();
  }

  // Weather belongs to each scene layer so room clipping also dissolves.
  void _paintWeather(
    Canvas canvas,
    Size size,
    ChristmasPreset scene,
    double seconds,
    List<WinterFlake> snow,
  ) {
    _effectPaint.color = const Color(0x99f4f4e9);
    canvas.save();
    if (scene == ChristmasPreset.tree) {
      // Snow belongs outside the room window, never on the indoor floor/host.
      canvas.clipRect(
        Rect.fromLTWH(
          size.width * .055,
          size.height * .20,
          size.width * .25,
          size.height * .29,
        ),
      );
    }
    for (final flake in snow) {
      final p = flake.position(seconds);
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        flake.radius * .7,
        _effectPaint,
      );
    }
    canvas.restore();
  }

  void _paintScene(Canvas c, Size s, ChristmasPreset scene, double seconds) {
    c.drawPicture(_scenery[scene]!);
    final unit = s.shortestSide / 1050;
    // Slow continuous lamp glow, never an on/off flash.
    _effectPaint.color = Color.fromRGBO(
      255,
      222,
      155,
      .55 + .12 * math.sin(seconds * math.pi / 5),
    );
    for (var i = 0; i < 15; i++) {
      final x = s.width * (.04 + i * .065);
      final y = s.height * (.09 + .025 * math.sin(i / 14 * math.pi));
      c.drawCircle(Offset(x, y), 3.5 * unit, _effectPaint);
    }
    if (scene == ChristmasPreset.journey) {
      final flight = ((seconds - 24) / 26).clamp(0.0, 1.0);
      if (seconds >= 24 && seconds <= 50) {
        final opacity = math.min(1.0, math.min(flight * 8, (1 - flight) * 8));
        final x = s.width * (-.35 + 1.7 * flight);
        final y = s.height * (.21 - .035 * math.sin(flight * math.pi));
        _vehicle(c, s, Offset(x, y), opacity, seconds);
      }
      // Santa greets beside the host before boarding; returns after landing.
      final presence = seconds < 22
          ? ((22 - seconds) / 3).clamp(0.0, 1.0)
          : seconds > 52
          ? ((seconds - 52) / 3).clamp(0.0, 1.0)
          : 0.0;
      if (presence > 0) {
        c.save();
        c.translate(s.width * .93, s.height * .78);
        c.scale(unit);
        c.saveLayer(
          const Rect.fromLTWH(-65, -180, 140, 290),
          _effectPaint..color = Color.fromRGBO(255, 255, 255, presence),
        );
        c.drawPicture(_santa);
        _linePaint.color = const Color(_red);
        _linePaint.strokeWidth = 10;
        c.drawLine(
          const Offset(-30, -70),
          Offset(-54, -92 - 5 * math.sin(seconds * math.pi / 3)),
          _linePaint,
        );
        _linePaint.strokeWidth = 1.5;
        c.restore();
        c.restore();
      }
    }
    if (scene == ChristmasPreset.tree || scene == ChristmasPreset.village) {
      c.save();
      c.translate(s.width * .93, s.height * .78);
      c.scale(unit * .65);
      _person(c, _red, scarf: _gold);
      c.restore();
    }
  }

  void _vehicle(
    Canvas c,
    Size size,
    Offset at,
    double opacity,
    double seconds,
  ) {
    c.save();
    c.translate(at.dx, at.dy);
    // The entire team remains proportional to the viewport in tall layouts.
    c.scale(math.min(size.shortestSide / 1050, size.width / 650));
    c.saveLayer(
      const Rect.fromLTWH(-135, -170, 650, 275),
      _effectPaint..color = Color.fromRGBO(255, 255, 255, opacity),
    );
    c.save();
    c.translate(-30, -12);
    c.scale(.55);
    c.drawPicture(_santa);
    c.restore();
    c.drawPicture(_sleigh);
    _linePaint.color = const Color(_gold);
    final rein = Path()
      ..moveTo(30, -30)
      ..quadraticBezierTo(180, 30, 360, -45);
    c.drawPath(rein, _linePaint);
    for (var i = 0; i < 2; i++) {
      c.save();
      c.translate(185 + i * 155, math.sin(seconds * math.pi / 2 + i) * 5);
      c.drawPicture(_deer);
      c.restore();
    }
    c.restore();
    c.restore();
  }

  void _background(
    Canvas c,
    Size s,
    ChristmasPreset scene,
    ChristmasTimeOfDay lighting,
  ) {
    final room = scene == ChristmasPreset.tree;
    _sky(c, s, lighting);
    if (room) _room(c, s, lighting);
    c.saveLayer(
      Offset.zero & s,
      Paint()
        ..colorFilter = ColorFilter.mode(
          lighting.materialTint,
          BlendMode.modulate,
        ),
    );
    final floor = Path()
      ..moveTo(0, s.height * .79)
      ..quadraticBezierTo(s.width * .4, s.height * .73, s.width, s.height * .80)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    _shape(c, floor, room ? 0xffc7a582 : ChristmasColors.snow);
    final string = Path()
      ..moveTo(0, s.height * .08)
      ..quadraticBezierTo(
        s.width * .5,
        s.height * .15,
        s.width,
        s.height * .08,
      );
    c.drawPath(
      string,
      Paint()
        ..color = const Color(_ink)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    if (room) {
      _at(c, s, .17, .77, 2.4, (c) => _tree(c));
      _at(c, s, .34, .81, .9, (c) => _gifts(c));
      _at(c, s, .91, .85, .85, (c) => _table(c));
      // A quiet framed wash, not baked text, leaves room for live Flutter UI.
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            s.width * .38,
            s.height * .29,
            s.width * .28,
            s.height * .25,
          ),
          const Radius.circular(12),
        ),
        Paint()..color = const Color(0x18ffffff),
      );
    } else {
      _at(c, s, .08, .77, 1.8, (c) => _tree(c, snow: true));
      _at(c, s, .26, .80, 1.25, (c) => _tree(c, snow: true));
      if (scene == ChristmasPreset.village) {
        for (var i = 0; i < 4; i++) {
          _at(
            c,
            s,
            .14 + i * .145,
            .78 + (i % 2) * .025,
            .9,
            (c) => _house(c, i),
          );
        }
        _at(c, s, .69, .79, .7, (c) => _tree(c));
        _at(c, s, .38, .82, .38, (c) => _person(c, 0xff496a80, scarf: _red));
        _at(c, s, .49, .82, .34, (c) => _person(c, 0xff8b674b, scarf: _gold));
      } else {
        _at(c, s, .35, .76, .8, (c) => _house(c, 0));
        _at(c, s, .55, .78, .7, (c) => _gifts(c));
      }
      _at(c, s, .73, .82, 1, (c) => _lamp(c));
    }
    _details(c, s, scene);
    c.restore();
    _illumination(c, s, scene, lighting);
  }

  static void _sky(Canvas c, Size s, ChristmasTimeOfDay lighting) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, s.height * .76),
          [lighting.skyTop, lighting.horizon],
          [0, 1],
        ),
    );
    // Quiet, fixed celestial light: time of day never follows the 60 s clock.
    if (lighting == ChristmasTimeOfDay.daylight ||
        lighting == ChristmasTimeOfDay.sunset) {
      final center = Offset(
        s.width * .66,
        s.height * (lighting == ChristmasTimeOfDay.sunset ? .58 : .22),
      );
      c.drawCircle(
        center,
        s.shortestSide * .18,
        Paint()
          ..shader = ui.Gradient.radial(center, s.shortestSide * .18, [
            const Color(0x55ffe0a6),
            const Color(0x00ffe0a6),
          ]),
      );
      c.drawCircle(
        center,
        s.shortestSide * .034,
        Paint()..color = const Color(0xffffdfaa),
      );
    } else {
      c.drawCircle(
        Offset(s.width * .86, s.height * .18),
        s.shortestSide * .019,
        Paint()..color = const Color(0xffe6e5d7),
      );
      if (lighting.isNight) {
        for (var i = 0; i < 22; i++) {
          final x = ((i * 43 + 17) % 97) / 97 * s.width;
          final y = (.05 + ((i * 29) % 83) / 83 * .34) * s.height;
          c.drawCircle(
            Offset(x, y),
            i.isEven ? .8 : .5,
            Paint()..color = const Color(0x999faec7),
          );
        }
      }
    }
  }

  static void _at(
    Canvas c,
    Size s,
    double x,
    double y,
    double scale,
    void Function(Canvas) draw,
  ) {
    c.save();
    c.translate(s.width * x, s.height * y);
    c.scale(s.shortestSide / 1050 * scale);
    draw(c);
    c.restore();
  }

  static void _shape(Canvas c, Path p, int fill, {double width = 2}) {
    c.drawPath(p, Paint()..color = Color(fill));
    c.drawPath(
      p,
      Paint()
        ..color = const Color(_ink)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
    c.save();
    c.translate(1.2, .6);
    c.drawPath(
      p,
      Paint()
        ..color = const Color(0x35293a44)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );
    c.restore();
  }

  static Path _poly(List<Offset> points) => Path()..addPolygon(points, true);
  static void _box(Canvas c, Rect r, int color) => _shape(
    c,
    Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(3))),
    color,
  );
  static void _star(Canvas c, Offset at, double radius) {
    final points = [
      for (var i = 0; i < 10; i++)
        Offset(
          at.dx +
              math.cos(-math.pi / 2 + i * math.pi / 5) *
                  (i.isEven ? radius : radius * .43),
          at.dy +
              math.sin(-math.pi / 2 + i * math.pi / 5) *
                  (i.isEven ? radius : radius * .43),
        ),
    ];
    _shape(c, _poly(points), _gold, width: 1);
  }

  static void _tree(Canvas c, {bool snow = false}) {
    _box(c, const Rect.fromLTWH(-11, -22, 22, 32), 0xff7c6250);
    for (var i = 3; i >= 0; i--) {
      final y = -205.0 + i * 43, w = 35.0 + i * 12;
      final tier = Path()
        ..moveTo(0, y)
        ..cubicTo(-w * .25, y + 27, -w * .58, y + 49, -w - 7, y + 75)
        ..quadraticBezierTo(-w * .65, y + 79, -w * .36, y + 70)
        ..quadraticBezierTo(0, y + 83, w * .31, y + 72)
        ..quadraticBezierTo(w * .70, y + 80, w + 10, y + 75)
        ..cubicTo(w * .65, y + 45, w * .22, y + 24, 0, y)
        ..close();
      _shape(c, tier, i.isEven ? _pine : 0xff386b5a);
      c.save();
      c.clipPath(tier);
      for (var row = 0; row < 8; row++) {
        final yy = y + 20 + row * 8, half = w * (row + 2) / 10;
        for (final sign in [-1.0, 1.0]) {
          c.drawLine(
            Offset(sign * 2, yy - 7),
            Offset(sign * half, yy + 7),
            Paint()
              ..color = const Color(0x885d8b72)
              ..strokeWidth = 1.2,
          );
          for (var j = 1; j < 5; j++) {
            final x = sign * half * j / 5;
            c.drawLine(
              Offset(x, yy + j * 2),
              Offset(x + sign * 5, yy + j * 2 + 4),
              Paint()
                ..color = const Color(0x88608668)
                ..strokeWidth = .7,
            );
          }
        }
      }
      c.restore();
      if (snow) {
        c.drawPath(
          Path()
            ..moveTo(0, y)
            ..quadraticBezierTo(-w * .44, y + 47, -w - 4, y + 73),
          Paint()
            ..color = const Color(0xffe6ede7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round,
        );
        c.drawPath(
          Path()
            ..moveTo(-w * .63, y + 68)
            ..quadraticBezierTo(-w * .14, y + 78, w * .32, y + 70),
          Paint()
            ..color = const Color(0xffd5e4dd)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      } else {
        final ribbon = Path()
          ..moveTo(-w * .75, y + 51)
          ..quadraticBezierTo(0, y + 76, w * .82, y + 58);
        c.drawPath(
          ribbon,
          Paint()
            ..color = const Color(_gold)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.3,
        );
        for (var j = 0; j < 5; j++) {
          final at = Offset(-w * .65 + j * w * .32, y + 53 + (j % 2) * 10);
          c.drawLine(
            at - const Offset(0, 5),
            at,
            Paint()
              ..color = const Color(_gold)
              ..strokeWidth = .7,
          );
          c.drawCircle(
            at,
            3.8,
            Paint()..color = Color(j.isEven ? _red : _gold),
          );
          c.drawCircle(
            at - const Offset(1, 1.3),
            1,
            Paint()..color = const Color(0xbbfff0cf),
          );
        }
      }
    }
    if (!snow) _star(c, const Offset(0, -213), 17);
  }

  static void _gifts(Canvas c) {
    for (var i = 0; i < 3; i++) {
      final x = -55 + i * 40.0, y = -30 - (i % 2) * 24.0;
      _box(c, Rect.fromLTWH(x, y, 38, 35), i.isEven ? _red : 0xff4c7c78);
      c.drawLine(
        Offset(x + 19, y),
        Offset(x + 19, y + 35),
        Paint()
          ..color = const Color(_gold)
          ..strokeWidth = 4,
      );
      c.drawLine(
        Offset(x, y + 13),
        Offset(x + 38, y + 13),
        Paint()
          ..color = const Color(_gold)
          ..strokeWidth = 3,
      );
      _star(c, Offset(x + 19, y - 4), 7);
    }

    for (var i = 0; i < 3; i++) {
      final x = -55 + i * 40.0, y = -30 - (i % 2) * 24.0;
      c.drawPath(
        _poly([
          Offset(x + 38, y),
          Offset(x + 44, y + 5),
          Offset(x + 44, y + 35),
          Offset(x + 38, y + 35),
        ]),
        Paint()..color = const Color(0xff8f7860),
      );
      for (var j = 0; j < 4; j++) {
        c.drawCircle(
          Offset(x + 6 + j * 8, y + 27),
          1,
          Paint()..color = const Color(0xaaefdab1),
        );
      }
      final bow = Path()
        ..moveTo(x + 19, y)
        ..cubicTo(x - 1, y - 17, x + 5, y - 23, x + 19, y)
        ..cubicTo(x + 34, y - 23, x + 43, y - 13, x + 19, y);
      c.drawPath(
        bow,
        Paint()
          ..color = const Color(_gold)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7,
      );
    }
  }

  static void _table(Canvas c) {
    _box(c, const Rect.fromLTWH(-48, -65, 8, 66), 0xff745447);
    _box(c, const Rect.fromLTWH(40, -65, 8, 66), 0xff745447);
    _box(c, const Rect.fromLTWH(-62, -76, 124, 14), _red);
    c.save();
    c.translate(5, -80);
    c.scale(.65);
    _gifts(c);
    c.restore();
  }

  static void _house(Canvas c, int variant) {
    final colors = [0xffad6d56, 0xffb7996e, 0xff67858a, 0xff8c6b6d];
    _box(c, const Rect.fromLTWH(-70, -120, 140, 125), colors[variant % 4]);
    _shape(
      c,
      _poly(const [Offset(-85, -117), Offset(0, -187), Offset(86, -117)]),
      0xffe7e8d6,
    );
    _box(c, const Rect.fromLTWH(-16, -65, 32, 65), 0xff4a5353);
    for (final x in [-50.0, 28.0]) {
      _box(c, Rect.fromLTWH(x, -88, 24, 31), 0xffefcf85);
      c.drawLine(
        Offset(x + 12, -88),
        Offset(x + 12, -57),
        Paint()
          ..color = const Color(_ink)
          ..strokeWidth = 2,
      );
    }
    for (var i = 0; i < 8; i++) {
      c.drawCircle(
        Offset(-60 + i * 17, -115),
        3,
        Paint()..color = const Color(_gold),
      );
    }
    _shape(
      c,
      Path()..addOval(const Rect.fromLTWH(-14, -95, 28, 28)),
      _pine,
      width: 1,
    );
    _star(c, const Offset(0, -81), 6);

    // Thick snow on eaves, masonry foundation, door boards and shuttered panes.
    for (var i = 0; i < 5; i++) {
      final x = -62 + i * 29.0;
      c.drawLine(
        Offset(x, -112),
        Offset(x + 3, -102 - (i % 3) * 3),
        Paint()
          ..color = const Color(0xffedf0e3)
          ..strokeWidth = 2,
      );
    }
    _box(c, const Rect.fromLTWH(38, -170, 17, 37), 0xff987d65);
    _box(c, const Rect.fromLTWH(34, -174, 25, 6), 0xffecebda);
    for (var i = 0; i < 6; i++) {
      final y = -108 + i * 17.0;
      c.drawLine(
        Offset(-67, y),
        Offset(66, y),
        Paint()
          ..color = const Color(0x33765e4d)
          ..strokeWidth = .8,
      );
    }
    for (final x in [-50.0, 28.0]) {
      for (final dx in [-7.0, 26.0]) {
        _box(c, Rect.fromLTWH(x + dx, -89, 5, 33), 0xff8b9b81);
        for (var i = 0; i < 5; i++) {
          c.drawLine(
            Offset(x + dx, -84 + i * 6.0),
            Offset(x + dx + 5, -84 + i * 6.0),
            Paint()
              ..color = const Color(0xff5d7468)
              ..strokeWidth = .7,
          );
        }
      }
      c.drawLine(
        Offset(x, -73),
        Offset(x + 24, -73),
        Paint()
          ..color = const Color(0xff8c8069)
          ..strokeWidth = 1,
      );
      _box(c, Rect.fromLTWH(x - 3, -56, 30, 4), 0xffdfdfce);
    }
    for (var i = 0; i < 4; i++) {
      c.drawLine(
        Offset(-11 + i * 7.0, -61),
        Offset(-11 + i * 7.0, -2),
        Paint()
          ..color = const Color(0xff7d8376)
          ..strokeWidth = .8,
      );
    }
    c.drawCircle(const Offset(9, -29), 2, Paint()..color = const Color(_gold));
    _box(c, const Rect.fromLTWH(-74, 1, 148, 6), 0xffaeb9aa);
    _box(c, const Rect.fromLTWH(-26, 5, 52, 5), 0xffc7d3c7);
  }

  static void _lamp(Canvas c) {
    _box(c, const Rect.fromLTWH(-3, -145, 6, 145), _ink);
    c.drawCircle(
      const Offset(0, -151),
      25,
      Paint()..color = const Color(0x26ffe1a0),
    );
    _box(c, const Rect.fromLTWH(-13, -171, 26, 38), _gold);
    _shape(
      c,
      _poly(const [Offset(-18, -171), Offset(0, -187), Offset(18, -171)]),
      _ink,
    );
    _star(c, const Offset(0, -100), 7);
  }

  static void _person(Canvas c, int coat, {required int scarf}) {
    _box(c, const Rect.fromLTWH(-18, -10, 12, 56), _ink);
    _box(c, const Rect.fromLTWH(6, -10, 12, 56), _ink);
    _shape(
      c,
      _poly(const [
        Offset(-25, -75),
        Offset(22, -75),
        Offset(30, 0),
        Offset(-30, 0),
      ]),
      coat,
    );
    _shape(
      c,
      Path()..addOval(const Rect.fromLTWH(-19, -113, 38, 39)),
      0xffd5a77d,
    );
    _box(c, const Rect.fromLTWH(-23, -117, 46, 12), coat);
    _box(c, const Rect.fromLTWH(-22, -79, 44, 10), scarf);
    _box(c, const Rect.fromLTWH(9, -75, 10, 37), scarf);
    c.drawCircle(const Offset(7, -96), 2, Paint()..color = const Color(_ink));
  }

  static void _drawSanta(Canvas c) {
    _box(c, const Rect.fromLTWH(-22, -4, 17, 85), _red);
    _box(c, const Rect.fromLTWH(7, -4, 17, 85), _red);
    _box(c, const Rect.fromLTWH(-27, 76, 29, 14), _ink);
    _box(c, const Rect.fromLTWH(3, 76, 34, 14), _ink);
    _shape(
      c,
      _poly(const [
        Offset(-34, -92),
        Offset(33, -92),
        Offset(40, 5),
        Offset(-41, 5),
      ]),
      _red,
    );
    _box(c, const Rect.fromLTWH(-40, -20, 80, 10), _ink);
    _box(c, const Rect.fromLTWH(-9, -23, 18, 16), _gold);
    _box(c, const Rect.fromLTWH(-4, -75, 8, 48), _paper);
    _shape(
      c,
      Path()..addOval(const Rect.fromLTWH(-26, -137, 52, 55)),
      0xffdfb387,
    );
    _shape(
      c,
      _poly(const [
        Offset(-30, -111),
        Offset(-22, -81),
        Offset(0, -62),
        Offset(27, -87),
        Offset(29, -113),
        Offset(4, -98),
      ]),
      0xfff1ead6,
    );
    _shape(
      c,
      _poly(const [
        Offset(-28, -137),
        Offset(-6, -173),
        Offset(27, -151),
        Offset(31, -132),
      ]),
      _red,
    );
    _box(c, const Rect.fromLTWH(-31, -139, 63, 12), _paper);
    c.drawCircle(
      const Offset(30, -154),
      8,
      Paint()..color = const Color(_paper),
    );
    for (final x in [-11.0, 11.0]) {
      c.drawCircle(Offset(x, -119), 2.2, Paint()..color = const Color(_ink));
    }
    c.drawCircle(
      const Offset(0, -108),
      5,
      Paint()..color = const Color(0xffbc7761),
    );
    _box(c, const Rect.fromLTWH(32, -80, 12, 58), _red);
  }

  static void _drawSleigh(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-95, -48),
        Offset(-74, 28),
        Offset(32, 28),
        Offset(72, -43),
        Offset(49, -59),
        Offset(26, -15),
        Offset(-55, -15),
        Offset(-66, -58),
      ]),
      _red,
    );
    final runner = Path()
      ..moveTo(-111, 40)
      ..quadraticBezierTo(-85, 60, -66, 46)
      ..lineTo(53, 46)
      ..quadraticBezierTo(91, 44, 92, 16);
    c.drawPath(
      runner,
      Paint()
        ..color = const Color(_gold)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    c.drawLine(
      const Offset(-55, 27),
      const Offset(-55, 45),
      Paint()
        ..color = const Color(_ink)
        ..strokeWidth = 3,
    );
    c.drawLine(
      const Offset(25, 27),
      const Offset(25, 45),
      Paint()
        ..color = const Color(_ink)
        ..strokeWidth = 3,
    );
    _star(c, const Offset(-23, 6), 12);

    // Original side-panel scroll and runner joints, within existing cutout bounds.
    final scroll = Path()
      ..moveTo(-75, -28)
      ..cubicTo(-20, -68, 25, -20, 71, -53);
    c.drawPath(
      scroll,
      Paint()
        ..color = const Color(_gold)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final x in [-62.0, 21.0, 65.0]) {
      c.drawCircle(Offset(x, -7), 2, Paint()..color = const Color(0xffd0b38b));
    }
  }

  static void _drawDeer(Canvas c) {
    _shape(
      c,
      Path()..addOval(const Rect.fromLTWH(-53, -42, 94, 43)),
      0xffa77e59,
    );
    _shape(
      c,
      _poly(const [
        Offset(27, -25),
        Offset(44, -90),
        Offset(64, -92),
        Offset(57, -19),
      ]),
      0xffa77e59,
    );
    _shape(
      c,
      Path()..addOval(const Rect.fromLTWH(42, -105, 56, 30)),
      0xffb18b65,
    );
    final stroke = Paint()
      ..color = const Color(_ink)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final x = -35 + i * 20.0;
      c.drawLine(Offset(x, -6), Offset(x + (i.isEven ? -19 : 18), 29), stroke);
      c.drawLine(
        Offset(x + (i.isEven ? -19 : 18), 29),
        Offset(x + (i.isEven ? -27 : 27), 34),
        stroke,
      );
    }
    for (final x in [57.0, 70.0]) {
      c.drawLine(Offset(x, -102), Offset(x - 7, -135), stroke);
      c.drawLine(Offset(x - 4, -120), Offset(x - 22, -128), stroke);
      c.drawLine(Offset(x - 5, -129), Offset(x + 4, -143), stroke);
    }
    c.drawLine(
      const Offset(33, -37),
      const Offset(55, -69),
      Paint()
        ..color = const Color(_red)
        ..strokeWidth = 8,
    );
    c.drawCircle(const Offset(79, -92), 2, Paint()..color = const Color(_ink));
    c.drawCircle(
      const Offset(95, -87),
      4,
      Paint()..color = const Color(0xff765447),
    );

    for (var i = 0; i < 9; i++) {
      final x = -40 + i * 8.0;
      c.drawLine(
        Offset(x, -33),
        Offset(x + 4, -28 + (i % 2) * 3),
        Paint()
          ..color = const Color(0xffc19b73)
          ..strokeWidth = .8,
      );
    }
    for (var i = 0; i < 3; i++) {
      c.drawCircle(
        Offset(38 + i * 5.0, -43 - i * 8),
        2,
        Paint()..color = const Color(_gold),
      );
    }
  }

  static void _room(Canvas c, Size s, ChristmasTimeOfDay light) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..color = Color.lerp(
          const Color(0xffebd8b8),
          light.skyTop,
          light == ChristmasTimeOfDay.daylight ? .03 : .18,
        )!,
    );
    final frame = Rect.fromLTWH(
      s.width * .055,
      s.height * .20,
      s.width * .25,
      s.height * .29,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(frame.inflate(5), const Radius.circular(4)),
      Paint()..color = const Color(0xffa88965),
    );
    c.save();
    c.clipRect(frame);
    c.translate(frame.left, frame.top);
    _sky(c, frame.size, light);
    c.restore();
    for (final fraction in [.0, .5, 1.0]) {
      c.drawLine(
        Offset(frame.left + frame.width * fraction, frame.top),
        Offset(frame.left + frame.width * fraction, frame.bottom),
        Paint()
          ..color = const Color(0xffd7c09d)
          ..strokeWidth = 3,
      );
    }
    c.drawLine(
      Offset(frame.left, frame.center.dy),
      Offset(frame.right, frame.center.dy),
      Paint()
        ..color = const Color(0xffd7c09d)
        ..strokeWidth = 3,
    );
    c.drawRect(
      Rect.fromLTWH(0, s.height * .61, s.width, s.height * .18),
      Paint()..color = const Color(0xffcdb795),
    );
    for (var i = 0; i < 14; i++) {
      final x = s.width * i / 14;
      c.drawLine(
        Offset(x, s.height * .62),
        Offset(x, s.height * .79),
        Paint()
          ..color = const Color(0xffb69b7a)
          ..strokeWidth = 1,
      );
    }
    c.drawLine(
      Offset(0, s.height * .61),
      Offset(s.width, s.height * .61),
      Paint()
        ..color = const Color(0xffead5b4)
        ..strokeWidth = 3,
    );
  }

  static void _details(Canvas c, Size s, ChristmasPreset scene) {
    if (scene == ChristmasPreset.tree) {
      for (var i = 0; i < 7; i++) {
        final y = s.height * (.80 + i * .028);
        c.drawLine(
          Offset(0, y),
          Offset(s.width, y),
          Paint()
            ..color = const Color(0x447b6653)
            ..strokeWidth = 1,
        );
      }
    } else {
      // Small footprints and snowbank contours, kept below the quiet text area.
      for (var i = 0; i < 13; i++) {
        final x = s.width * (.17 + i * .035),
            y = s.height * (.85 + (i % 2) * .012);
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 3, height: 1.5),
          Paint()..color = const Color(0x4488a39c),
        );
      }
      c.drawPath(
        Path()
          ..moveTo(0, s.height * .92)
          ..quadraticBezierTo(
            s.width * .2,
            s.height * .89,
            s.width * .56,
            s.height * .94,
          ),
        Paint()
          ..color = const Color(0x447e9e9a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  static void _illumination(
    Canvas c,
    Size s,
    ChristmasPreset scene,
    ChristmasTimeOfDay light,
  ) {
    if (!light.lampsOn) return;
    if (scene == ChristmasPreset.village) {
      for (var i = 0; i < 4; i++) {
        _at(c, s, .14 + i * .145, .78 + (i % 2) * .025, .9, (c) {
          for (final x in [-50.0, 28.0]) {
            final at = Offset(x + 12, -73);
            c.drawCircle(
              at,
              25,
              Paint()
                ..shader = ui.Gradient.radial(at, 25, [
                  const Color(0x55ffd490),
                  const Color(0x00ffd490),
                ]),
            );
            c.drawRect(
              Rect.fromLTWH(x + 1, -87, 22, 29),
              Paint()..color = const Color(0xfff0ce8b),
            );
            c.drawLine(
              Offset(x + 12, -88),
              Offset(x + 12, -57),
              Paint()
                ..color = const Color(0xff817962)
                ..strokeWidth = 1,
            );
            c.drawLine(
              Offset(x, -73),
              Offset(x + 24, -73),
              Paint()
                ..color = const Color(0xff817962)
                ..strokeWidth = 1,
            );
          }
        });
      }
    }
    if (scene != ChristmasPreset.tree) {
      final at = Offset(
        s.width * .73,
        s.height * .82 - s.shortestSide / 1050 * 151,
      );
      final r = s.shortestSide * .065;
      c.drawCircle(
        at,
        r,
        Paint()
          ..shader = ui.Gradient.radial(at, r, [
            const Color(0x77ffd590),
            const Color(0x00ffd590),
          ]),
      );
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    host.dispose();
    for (final picture in _scenery.values) {
      picture.dispose();
    }
    _scenery.clear();
    _santa.dispose();
    _deer.dispose();
    _sleigh.dispose();
  }
}
