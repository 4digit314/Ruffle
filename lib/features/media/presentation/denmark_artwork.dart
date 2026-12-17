import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/denmark_theme.dart';
import '../application/scene_contract.dart';
import 'host_rig.dart';

const _ink = DenmarkColors.ink, _paper = DenmarkColors.paper;
const _stone = DenmarkColors.stone, _roof = DenmarkColors.roof;
const _sea = DenmarkColors.sea, _pine = DenmarkColors.pine;
const _red = DenmarkColors.red, _gold = DenmarkColors.gold;

/// Separate regional artwork, with six size-bound scenery pictures and two
/// reusable boat/bicycle cut-outs. No cached frame history or growing size cache.
final class DenmarkArtwork {
  DenmarkArtwork() {
    _boat = _record(_drawBoat);
    _bicycle = _record(_drawBicycle);
  }
  final host = HostArtwork(denmarkContent[DenmarkPreset.nyhavn]!.skin);
  late final ui.Picture _boat, _bicycle;
  final _scenery = <DenmarkPreset, ui.Picture>{};
  final _effect = Paint();
  Size? _size;
  DenmarkTimeOfDay? _lighting;
  bool _disposed = false;
  int sceneryBuilds = 0;
  int get pictureCount => _scenery.length + (_disposed ? 0 : 2);
  int get approximatePictureBytes => _disposed
      ? 0
      : [
          ..._scenery.values,
          _boat,
          _bicycle,
        ].fold(0, (n, p) => n + p.approximateBytesUsed);
  Future<void> prepare() => host.prepare();
  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  void _prepareSize(Size size, DenmarkTimeOfDay lighting) {
    assert(!_disposed);
    if (_size == size && _lighting == lighting) return;
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _size = size;
    _lighting = lighting;
    for (final scene in denmarkLeaves) {
      _scenery[scene] = _record((c) => _background(c, size, scene, lighting));
      sceneryBuilds++;
    }
  }

  void paint(
    Canvas c,
    Size size,
    DenmarkPreset preset,
    SceneRole role,
    double seconds, {
    double? ambientSeconds,
    DenmarkTimeOfDay timeOfDay = DenmarkTimeOfDay.daylight,
  }) {
    if (size.isEmpty) return;
    _prepareSize(size, timeOfDay);
    final world = role == SceneRole.poster ? 0.0 : ambientSeconds ?? seconds;
    c.save();
    c.clipRect(Offset.zero & size);
    if (preset == DenmarkPreset.montage && role == SceneRole.poster) {
      c.drawColor(const Color(_paper), BlendMode.src);
      final portrait = size.height > size.width, columns = portrait ? 2 : 3;
      final card = Size(
        size.width * (portrait ? .43 : .29),
        size.height * (portrait ? .17 : .24),
      );
      for (var i = 0; i < denmarkLeaves.length; i++) {
        c.save();
        c.translate(
          size.width * (.03 + (i % columns) * (portrait ? .50 : .325)),
          size.height * (.04 + (i ~/ columns) * (portrait ? .23 : .30)),
        );
        c.clipRect(Offset.zero & card);
        _background(c, card, denmarkLeaves[i], timeOfDay);
        _motion(c, card, denmarkLeaves[i], 0);
        c.drawRect(
          Offset.zero & card,
          Paint()
            ..color = const Color(_ink)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        c.restore();
      }
    } else {
      final story = denmarkMoment(preset, world);
      _scene(c, size, story.scene, story.seconds);
      if (story.next != null) {
        c.saveLayer(
          Offset.zero & size,
          _effect..color = Color.fromRGBO(255, 255, 255, story.blend),
        );
        _scene(c, size, story.next!, 0);
        c.restore();
      }
    }
    c.save();
    final shift = denmarkHostShift(preset, role, seconds, size);
    c.translate(shift.dx, shift.dy);
    paintHost(
      c,
      size,
      host,
      denmarkPose(preset, role, seconds),
      geometry: denmarkContent[preset]!.geometry,
    );
    c.restore();
    if (role == SceneRole.celebration) {
      final p = (seconds / 3).clamp(0.0, 1.0);
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6,
            r = size.shortestSide * (.025 + .04 * math.sin(p * math.pi));
        final at = Offset(
          size.width * .80 + math.cos(a) * r,
          size.height * .63 + math.sin(a) * r,
        );
        c.drawLine(
          at,
          at + Offset(math.cos(a), math.sin(a)) * 4,
          _effect
            ..color = const Color(_gold)
            ..strokeWidth = 1.5,
        );
      }
    }
    c.restore();
  }

  void _scene(Canvas c, Size s, DenmarkPreset scene, double seconds) {
    c.drawPicture(_scenery[scene]!);
    _motion(c, s, scene, seconds);
  }

  static double _unit(Size s) =>
      math.min(s.shortestSide / 700, s.width * .44 / 500);
  void _motion(Canvas c, Size s, DenmarkPreset scene, double seconds) {
    final t = seconds % 60;
    for (var i = 0; i < 3; i++) {
      final p =
          (t / 60 + i / 3 + denmarkContent[scene]!.seeds.overlay % 19 / 19) % 1;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(s.width * p, s.height * (.13 + i * .023)),
          width: s.shortestSide * .16,
          height: s.shortestSide * .02,
        ),
        _effect
          ..color = Color.fromRGBO(255, 255, 255, .16 * math.sin(p * math.pi)),
      );
    }
    if (scene == DenmarkPreset.nyhavn) {
      c.save();
      c.translate(s.width * denmarkBoatX(t), s.height * .82);
      c.scale(math.min(s.shortestSide / 1050, s.width * .24 / 300));
      c.drawPicture(_boat);
      c.restore();
    }
    if (scene == DenmarkPreset.coast || scene == DenmarkPreset.nyhavn) {
      for (var i = 0; i < 6; i++) {
        final x = s.width * (.04 + i * .16);
        _line(
          c,
          Offset(x, s.height * (.84 + .003 * math.sin(t * math.pi / 5 + i))),
          Offset(x + s.width * .08, s.height * .84),
          0x557fb4b7,
          1,
        );
      }
    }
    if (scene == DenmarkPreset.cycling) {
      for (var i = 0; i < 2; i++) {
        c.save();
        c.translate(
          s.width * denmarkCycleX(t, phase: i / 2),
          s.height * (.80 + i * .045),
        );
        c.scale(math.min(s.shortestSide / 1050, s.width * .24 / 240));
        c.drawPicture(_bicycle);
        _cyclist(c, t + i * 5, i.isEven ? _pine : _red);
        c.restore();
      }
    }
    if (scene == DenmarkPreset.midsummer) {
      // A slow breathing flame, no sparks, strobe or copied festival graphics.
      c.save();
      c.translate(s.width * .24, s.height * .79);
      c.scale(_unit(s));
      final sway = math.sin(t * math.pi / 5) * 4;
      _shape(
        c,
        Path()
          ..moveTo(-30, 0)
          ..quadraticBezierTo(-39, -38, -9 + sway, -76)
          ..quadraticBezierTo(-13, -37, 11 + sway, -101)
          ..quadraticBezierTo(49, -29, 29, 0)
          ..close(),
        0xffd49b58,
        1,
      );
      _shape(
        c,
        Path()
          ..moveTo(-12, 0)
          ..quadraticBezierTo(-19, -24, 7 + sway, -58)
          ..quadraticBezierTo(31, -13, 15, 0)
          ..close(),
        0xffe6c27b,
        1,
      );
      c.restore();
    }
  }

  static void _background(
    Canvas c,
    Size s,
    DenmarkPreset scene,
    DenmarkTimeOfDay lighting,
  ) {
    _sky(c, s, lighting);
    c.saveLayer(
      Offset.zero & s,
      Paint()
        ..colorFilter = ColorFilter.mode(
          lighting.materialTint,
          BlendMode.modulate,
        ),
    );
    final water = scene == DenmarkPreset.nyhavn || scene == DenmarkPreset.coast;
    c.drawRect(
      Rect.fromLTWH(0, s.height * .73, s.width, s.height * .27),
      Paint()..color = Color(water ? _sea : 0xffc2c6ad),
    );
    c.drawRect(
      Rect.fromLTWH(0, s.height * .87, s.width, s.height * .13),
      Paint()..color = const Color(0xffccbea5),
    );
    c.save();
    c.translate(s.width * .23, s.height * .73);
    c.scale(_unit(s));
    switch (scene) {
      case DenmarkPreset.nyhavn:
        _nyhavn(c);
      case DenmarkPreset.roundTower:
        _roundTower(c);
      case DenmarkPreset.amalienborg:
        _amalienborg(c);
      case DenmarkPreset.coast:
        break;
      case DenmarkPreset.cycling:
        _town(c);
      case DenmarkPreset.midsummer:
        _square(c);
      case DenmarkPreset.montage:
        throw ArgumentError('montage contains postcards');
    }
    c.restore();
    if (scene == DenmarkPreset.nyhavn) {
      _box(
        c,
        Rect.fromLTWH(
          s.width * .71,
          s.height * .85,
          s.width * .29,
          s.height * .018,
        ),
        0xff9f8c70,
      );
      for (var i = 0; i < 4; i++) {
        _line(
          c,
          Offset(s.width * (.73 + i * .08), s.height * .85),
          Offset(s.width * (.73 + i * .08), s.height * .89),
          _ink,
          3,
        );
      }
    }
    if (scene == DenmarkPreset.coast) {
      c.drawPath(
        _poly([
          Offset(0, s.height * .74),
          Offset(s.width * .40, s.height * .78),
          Offset(s.width * .64, s.height * .81),
          Offset(s.width, s.height * .76),
          Offset(s.width, s.height),
          Offset(0, s.height),
        ]),
        Paint()..color = const Color(0xffd0c2a3),
      );
      // Lighthouse and cottage are grounded above the foreground dune.
      c.save();
      c.translate(s.width * .23, s.height * .73);
      c.scale(_unit(s));
      _lighthouse(c);
      c.restore();
      for (var i = 0; i < 8; i++) {
        final x = s.width * (.04 + i * .07);
        _line(
          c,
          Offset(x, s.height * .83),
          Offset(x + 4, s.height * .81),
          _pine,
          1,
        );
      }
    }
    if (scene == DenmarkPreset.cycling) {
      c.drawRect(
        Rect.fromLTWH(0, s.height * .77, s.width, s.height * .10),
        Paint()..color = const Color(0xffafa99a),
      );
      _line(
        c,
        Offset(0, s.height * .865),
        Offset(s.width, s.height * .865),
        _paper,
        2,
      );
    }
    if (scene == DenmarkPreset.midsummer) {
      for (final x in [.04, .37, .73, .97]) {
        _line(
          c,
          Offset(s.width * x, s.height * .72),
          Offset(s.width * x, s.height * .51),
          _ink,
          2,
        );
      }
      for (final left in [.04, .73]) {
        final right = left == .04 ? .37 : .97;
        c.drawPath(
          Path()
            ..moveTo(s.width * left, s.height * .51)
            ..quadraticBezierTo(
              s.width * (left + right) / 2,
              s.height * .59,
              s.width * right,
              s.height * .51,
            ),
          Paint()
            ..color = const Color(_ink)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
        for (var i = 0; i < 7; i++) {
          final p = i / 6,
              x = left + (right - left) * p,
              y = .51 + .16 * p * (1 - p);
          c.drawCircle(
            Offset(s.width * x, s.height * y),
            s.shortestSide * .005,
            Paint()..color = const Color(_gold),
          );
        }
      }
      _at(c, s, .24, .79, 1, (c) {
        _line(c, const Offset(-24, 0), const Offset(25, 11), 0xff7f6750, 7);
        _line(c, const Offset(-22, 12), const Offset(26, 0), 0xff7f6750, 7);
      });
      for (var i = 0; i < 3; i++) {
        _at(
          c,
          s,
          const [.06, .12, .38][i],
          .84,
          .58,
          (c) => _person(c, i.isEven ? _red : _pine),
        );
      }
      _at(c, s, .55, .82, .62, _musician);
    }
    _at(
      c,
      s,
      .93,
      .78,
      .82,
      (c) => _person(c, scene == DenmarkPreset.midsummer ? _red : _pine),
    );
    _details(c, s, scene);
    c.restore();
    _illumination(c, s, scene, lighting);
  }

  static void _sky(Canvas c, Size s, DenmarkTimeOfDay lighting) {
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
    if (lighting == DenmarkTimeOfDay.daylight ||
        lighting == DenmarkTimeOfDay.sunset) {
      final center = Offset(
        s.width * .66,
        s.height * (lighting == DenmarkTimeOfDay.sunset ? .58 : .22),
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
    c.scale(s.shortestSide / 700 * scale);
    draw(c);
    c.restore();
  }

  static void _line(
    Canvas c,
    Offset a,
    Offset b,
    int color, [
    double width = 2,
  ]) => c.drawLine(
    a,
    b,
    Paint()
      ..color = Color(color)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round,
  );
  static void _shape(Canvas c, Path p, int fill, [double width = 2]) {
    c.drawPath(p, Paint()..color = Color(fill));
    c.drawPath(
      p,
      Paint()
        ..color = const Color(_ink)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
    c.save();
    c.translate(1, .6);
    c.drawPath(
      p,
      Paint()
        ..color = const Color(0x332b3c44)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7,
    );
    c.restore();
  }

  static Path _poly(List<Offset> p) => Path()..addPolygon(p, true);
  static void _box(Canvas c, Rect r, int color) =>
      _shape(c, Path()..addRect(r), color);
  static void _oval(Canvas c, Rect r, int color) =>
      _shape(c, Path()..addOval(r), color);
  static void _window(
    Canvas c,
    double x,
    double y, [
    double w = 12,
    double h = 23,
  ]) {
    _box(c, Rect.fromLTWH(x, y, w, h), 0xff647d7e);
    _line(c, Offset(x + w / 2, y), Offset(x + w / 2, y + h), _paper, 1);
  }

  static void _gable(
    Canvas c,
    double x,
    double width,
    double height,
    int color,
  ) {
    _box(c, Rect.fromLTWH(x, -height, width, height), color);
    _masonry(c, Rect.fromLTWH(x, -height, width, height), course: 12);
    _shape(
      c,
      _poly([
        Offset(x - 3, -height),
        Offset(x + width / 2, -height - 36),
        Offset(x + width + 3, -height),
      ]),
      _roof,
    );
    final rows = math.min(3, ((height - 33) / 34).floor() + 1);
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < 2; col++) {
        _window(c, x + 8 + col * (width / 2), -height + 12 + row * 34, 11, 21);
      }
    }
    _box(c, Rect.fromLTWH(x + width * .39, -32, width * .22, 32), 0xff6c7870);

    for (final yy in [-height + 2, -height + 7, -12.0]) {
      _detailLine(
        c,
        Offset(x - 1, yy),
        Offset(x + width + 1, yy),
        0xffe9dbc0,
        1.8,
      );
    }
    for (var row = 0; row < 3; row++) {
      final y = -height - 5 - row * 8.0, half = width * .43 - row * width * .1;
      _detailLine(
        c,
        Offset(x + width / 2 - half, y),
        Offset(x + width / 2 + half, y),
        0xffb48a6f,
        .8,
      );
    }
    _detailLine(
      c,
      Offset(x + width * .73, -height - 17),
      Offset(x + width * .73, -height - 35),
      0xffb4a58c,
      4,
    );
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < 2; col++) {
        final xx = x + 8 + col * (width / 2), yy = -height + 12 + row * 34;
        _detailLine(
          c,
          Offset(xx - 2, yy - 3),
          Offset(xx + 13, yy - 3),
          0xffe9dcc3,
          1.8,
        );
        _detailLine(
          c,
          Offset(xx - 2, yy + 23),
          Offset(xx + 13, yy + 23),
          0xffa89e86,
          1.5,
        );
      }
    }
  }

  static void _nyhavn(Canvas c) {
    const colors = [
      0xffcfb975,
      0xffac6150,
      0xffa3b6aa,
      0xffd4bd9c,
      0xff788d99,
      0xffb9997a,
    ];
    for (var i = 0; i < 6; i++) {
      _gable(c, -193 + i * 66, 61, 143 + (i % 3) * 20, colors[i]);
    }
    _line(c, const Offset(-205, 6), const Offset(205, 6), _stone, 10);
    // Small moored sailing boat; original geometry without commercial branding.
    _shape(
      c,
      _poly(const [
        Offset(-160, 44),
        Offset(-56, 44),
        Offset(-77, 65),
        Offset(-145, 65),
      ]),
      0xff7b5d4c,
    );
    _line(c, const Offset(-106, 44), const Offset(-106, -61), _ink, 3);
    _line(c, const Offset(-106, -61), const Offset(-155, 36), _ink, 1);
    _line(c, const Offset(-106, -61), const Offset(-66, 35), _ink, 1);
    _line(c, const Offset(-148, 31), const Offset(-64, 31), _paper, 2);

    for (var i = 0; i < 8; i++) {
      final x = -185 + i * 51.0;
      _detailLine(c, Offset(x, 3), Offset(x, 15), 0xff4d605e, 4);
      _detailLine(c, Offset(x - 5, 2), Offset(x + 5, 2), 0xff586c68, 3);
      if (i < 7) {
        _detailLine(c, Offset(x, 9), Offset(x + 50, 9), 0xff8e8067, .8);
      }
    }
    for (var i = 0; i < 5; i++) {
      _detailLine(
        c,
        Offset(-151 + i * 18.0, 47),
        Offset(-144 + i * 17.0, 59),
        0xffc0a184,
        .8,
      );
    }
    _detailLine(
      c,
      const Offset(-106, -59),
      const Offset(-87, 34),
      0xffb8bfb0,
      .8,
    );
    _detailLine(
      c,
      const Offset(-157, 40),
      const Offset(-60, 40),
      0xffb1b5a4,
      1,
    );
    for (var i = 0; i < 4; i++) {
      c.drawOval(
        Rect.fromLTWH(-148 + i * 23.0, 49, 6, 9),
        Paint()..color = const Color(0xffdfd6bb),
      );
    }
  }

  static void _roundTower(Canvas c) {
    // Brick cylinder and observatory, with a compressed adjoining church wing.
    _box(c, const Rect.fromLTWH(28, -128, 156, 128), 0xffc7b38c);
    _shape(
      c,
      _poly(const [Offset(14, -128), Offset(88, -191), Offset(198, -128)]),
      _roof,
    );
    _box(c, const Rect.fromLTWH(-112, -285, 140, 285), 0xffc7a77b);
    c.drawRect(
      const Rect.fromLTWH(-112, -285, 140, 285),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-112, 0),
          const Offset(28, 0),
          const [Color(0x557f684d), Color(0x00ffffff), Color(0x557f684d)],
          [0, .44, 1],
        ),
    );
    _masonry(c, const Rect.fromLTWH(-111, -284, 138, 284), course: 8);

    c.drawOval(
      const Rect.fromLTWH(-112, -306, 140, 42),
      Paint()..color = const Color(0xffd7bd93),
    );
    _line(c, const Offset(-112, -285), const Offset(-112, 0), _ink);
    _line(c, const Offset(28, -285), const Offset(28, 0), _ink);
    _oval(c, const Rect.fromLTWH(-115, -315, 146, 28), _stone);
    for (var i = 0; i < 11; i++) {
      _line(
        c,
        Offset(-109 + i * 13, -314),
        Offset(-109 + i * 13, -333),
        _ink,
        1,
      );
    }
    _line(c, const Offset(-109, -333), const Offset(21, -333), _ink, 2);
    _shape(
      c,
      Path()
        ..moveTo(-85, -336)
        ..cubicTo(-84, -391, 1, -391, 3, -336)
        ..close(),
      0xff658c7c,
    );
    _box(c, const Rect.fromLTWH(-85, -340, 88, 9), _pine);
    for (var i = 0; i < 5; i++) {
      final y = -263 + i * 47.0;
      _window(c, -82, y, 16, 29);
      _window(c, -22, y + 10, 15, 29);
      _line(c, Offset(-106, y + 37), Offset(20, y + 37), 0x447f6e54, 1);
    }
    _shape(
      c,
      Path()
        ..moveTo(-66, 0)
        ..lineTo(-66, -46)
        ..quadraticBezierTo(-42, -77, -19, -46)
        ..lineTo(-19, 0)
        ..close(),
      0xff7b7f6a,
    );

    for (var i = 0; i < 14; i++) {
      final x = -105 + i * 9.0;
      _detailLine(c, Offset(x, -315), Offset(x, -331), 0xffa8aea0, .8);
    }
    _detailLine(
      c,
      const Offset(-42, -376),
      const Offset(-42, -342),
      0xffb4c5b3,
      1.4,
    );
    for (var i = 0; i < 4; i++) {
      final x = 44 + i * 34.0;
      _window(c, x, -109, 16, 49);
      _detailLine(c, Offset(x - 2, -112), Offset(x + 18, -112), 0xffe2d2b2, 2);
    }
    c.save();
    c.clipPath(
      _poly(const [Offset(14, -128), Offset(88, -191), Offset(198, -128)]),
    );
    for (var row = 0; row < 4; row++) {
      _detailLine(
        c,
        Offset(28 + row * 10.0, -136 - row * 11.0),
        Offset(183 - row * 16.0, -136 - row * 11.0),
        0xffc19574,
        .8,
      );
    }
    c.restore();
  }

  static void _palace(Canvas c) {
    _box(c, const Rect.fromLTWH(-92, -85, 184, 85), _stone);
    _masonry(c, const Rect.fromLTWH(-92, -85, 184, 85));
    _shape(
      c,
      _poly(const [
        Offset(-100, -85),
        Offset(-76, -124),
        Offset(74, -124),
        Offset(101, -85),
      ]),
      0xff74857d,
    );
    _box(c, const Rect.fromLTWH(-28, -110, 56, 110), 0xffe0d2b6);
    _shape(
      c,
      _poly(const [Offset(-36, -110), Offset(0, -135), Offset(36, -110)]),
      _stone,
    );
    for (var row = 0; row < 2; row++) {
      for (var i = 0; i < 6; i++) {
        _window(c, -80 + i * 29, -75 + row * 37, 13, 26);
      }
    }
    _box(c, const Rect.fromLTWH(-10, -31, 20, 31), 0xff677769);
    for (final x in [-24.0, 20.0]) {
      _line(c, Offset(x, -95), Offset(x, -2), _paper, 4);
    }

    for (var row = 0; row < 3; row++) {
      _detailLine(
        c,
        Offset(-93 + row * 7.0, -91 - row * 11.0),
        Offset(94 - row * 7.0, -91 - row * 11.0),
        0xffa7b1a3,
        .8,
      );
    }
    for (final x in [-74.0, -46.0, 48.0, 76.0]) {
      _detailLine(c, Offset(x, -120), Offset(x, -136), 0xffb7ad95, 4);
    }
    for (final y in [-80.0, -42.0, -4.0]) {
      _detailLine(c, Offset(-92, y), Offset(92, y), 0xffe3d8bb, 2);
    }
    for (var i = 0; i < 6; i++) {
      final x = -80 + i * 29.0;
      _detailLine(c, Offset(x - 2, -78), Offset(x + 16, -78), 0xffaa9f87, 1.5);
    }
  }

  static void _amalienborg(Canvas c) {
    // Four reduced palaces around an octagonal square; not one invented palace.
    _shape(
      c,
      _poly(const [
        Offset(-216, -127),
        Offset(-160, -196),
        Offset(160, -196),
        Offset(216, -127),
        Offset(216, 45),
        Offset(110, 105),
        Offset(-110, 105),
        Offset(-216, 45),
      ]),
      0xffc7c5b0,
      1,
    );
    _shape(
      c,
      _poly(const [
        Offset(-130, -38),
        Offset(-48, -81),
        Offset(55, -81),
        Offset(139, -38),
        Offset(139, 30),
        Offset(54, 73),
        Offset(-49, 73),
        Offset(-130, 30),
      ]),
      0xffbcb9a3,
    );
    for (var i = 0; i < 4; i++) {
      c.save();
      c.translate(i.isEven ? -119 : 119, i < 2 ? -127 : 6);
      c.scale(.67);
      _palace(c);
      c.restore();
    }
    // Original abstract horse/rider silhouette on a plinth, not traced sculpture.
    _box(c, const Rect.fromLTWH(-15, -35, 31, 42), _stone);
    _oval(c, const Rect.fromLTWH(-29, -64, 51, 19), 0xff62756a);
    _line(c, const Offset(-19, -50), const Offset(-22, -29), _pine, 5);
    _line(c, const Offset(14, -50), const Offset(23, -31), _pine, 5);
    _line(c, const Offset(17, -61), const Offset(28, -80), _pine, 9);
    _oval(c, const Rect.fromLTWH(22, -86, 19, 10), _pine);
    _line(c, const Offset(-3, -64), const Offset(-3, -88), _pine, 8);
    _oval(c, const Rect.fromLTWH(-10, -100, 14, 14), _pine);
    _line(c, const Offset(-27, -62), const Offset(-39, -49), _pine, 4);

    for (var i = 0; i < 7; i++) {
      final y = -64 + i * 22.0;
      _detailLine(c, Offset(-125, y), Offset(132, y), 0x44878c7d, .7);
    }
  }

  static void _lighthouse(Canvas c) {
    // Representative Danish coastal lighthouse, not a named site replica.
    _shape(
      c,
      _poly(const [
        Offset(-41, 0),
        Offset(-28, -257),
        Offset(28, -257),
        Offset(41, 0),
      ]),
      0xffe4ddc6,
    );
    _box(c, const Rect.fromLTWH(-34, -279, 68, 24), _pine);
    _box(c, const Rect.fromLTWH(-24, -310, 48, 31), 0xffd5cba7);
    _shape(
      c,
      _poly(const [Offset(-34, -310), Offset(0, -338), Offset(34, -310)]),
      _ink,
    );
    for (final x in [-19.0, 0.0, 19.0]) {
      _line(c, Offset(x, -308), Offset(x, -281), _ink, 2);
    }
    for (var i = 0; i < 4; i++) {
      _window(c, -6, -236 + i * 49, 12, 22);
    }
    _box(c, const Rect.fromLTWH(-12, -38, 24, 38), 0xff718074);
    _gable(c, 67, 103, 71, 0xffd1c5a5);
    _line(c, const Offset(-60, 9), const Offset(186, 9), 0xffb7ad88, 7);

    for (var i = 0; i < 5; i++) {
      final y = -254 + i * 47.0;
      _detailLine(
        c,
        Offset(-28 - i * 2.0, y),
        Offset(28 + i * 2.0, y),
        0xffc1bba4,
        1,
      );
    }
    for (var i = 0; i < 9; i++) {
      final x = -39 + i * 9.5;
      _detailLine(c, Offset(x, -278), Offset(x, -292), 0xff596c64, 1);
    }
    _detailLine(
      c,
      const Offset(-41, -293),
      const Offset(41, -293),
      0xff6b8176,
      2,
    );
    _detailLine(c, const Offset(-7, -36), const Offset(-7, -2), 0xffbec2a9, 1);
  }

  static void _town(Canvas c) {
    for (var i = 0; i < 4; i++) {
      _gable(
        c,
        -195 + i * 96,
        85,
        113 + (i % 2) * 34,
        i.isEven ? 0xffd0b188 : 0xff9eb1a2,
      );
    }
    _line(c, const Offset(-205, 10), const Offset(200, 10), _stone, 8);
  }

  static void _square(Canvas c) {
    _gable(c, -190, 99, 114, 0xffc6ae88);
    _gable(c, -70, 96, 143, 0xff9baea0);
    _gable(c, 49, 121, 123, 0xffbd9581);
    _line(c, const Offset(-204, 10), const Offset(185, 10), _stone, 6);
  }

  static void _drawBoat(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-150, -10),
        Offset(150, -10),
        Offset(118, 26),
        Offset(-117, 26),
      ]),
      0xffe8ddc0,
    );
    _line(c, const Offset(-135, 7), const Offset(130, 7), _pine, 6);
    _box(c, const Rect.fromLTWH(-105, -47, 181, 35), 0xffa9bcb0);
    for (var i = 0; i < 7; i++) {
      _window(c, -94 + i * 23, -41, 15, 22);
    }
    _shape(
      c,
      _poly(const [
        Offset(-119, -50),
        Offset(69, -50),
        Offset(95, -31),
        Offset(-119, -31),
      ]),
      0xffc7d1bd,
    );
    _box(c, const Rect.fromLTWH(92, -33, 34, 21), _stone);
    _line(c, const Offset(-128, -10), const Offset(-128, -37), _ink, 2);
    _line(c, const Offset(104, -35), const Offset(120, -43), _ink, 2);
  }

  static void _drawBicycle(Canvas c) {
    for (final x in [-72.0, 72.0]) {
      c.drawCircle(
        Offset(x, 0),
        37,
        Paint()
          ..color = const Color(_ink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
      c.drawCircle(
        Offset(x, 0),
        32,
        Paint()
          ..color = const Color(_paper)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    for (final pair in [
      [const Offset(-72, 0), const Offset(-28, -51)],
      [const Offset(-28, -51), const Offset(6, 0)],
      [const Offset(6, 0), const Offset(-72, 0)],
      [const Offset(6, 0), const Offset(45, -51)],
      [const Offset(45, -51), const Offset(-28, -51)],
      [const Offset(45, -51), const Offset(72, 0)],
    ]) {
      _line(c, pair[0], pair[1], _red, 4);
    }
    _line(c, const Offset(45, -51), const Offset(41, -75), _ink, 4);
    _line(c, const Offset(41, -75), const Offset(65, -75), _ink, 4);
    _line(c, const Offset(-28, -51), const Offset(-34, -67), _ink, 4);
    _line(c, const Offset(-45, -67), const Offset(-21, -67), _ink, 6);
  }

  static void _cyclist(Canvas c, double seconds, int coat) {
    final a = seconds * math.pi / 2,
        foot = Offset(6 + 14 * math.cos(a), 14 * math.sin(a));
    _line(
      c,
      const Offset(-30, -72),
      Offset(-11, -37 + math.sin(a) * 8),
      _ink,
      9,
    );
    _line(c, Offset(-11, -37 + math.sin(a) * 8), foot, _ink, 8);
    _line(c, const Offset(-30, -72), const Offset(-7, -119), coat, 26);
    _line(c, const Offset(-7, -113), const Offset(24, -89), coat, 9);
    _line(c, const Offset(24, -89), const Offset(48, -74), 0xffc99e7f, 7);
    c.save();
    c.translate(2, -3);
    _head(c);
    c.restore();
    _oval(c, const Rect.fromLTWH(-18, -144, 39, 14), coat);
    // Bounded wheel spokes share the pedal period; no stored animation frames.
    for (final x in [-72.0, 72.0]) {
      for (var i = 0; i < 4; i++) {
        final angle = a + i * math.pi / 2;
        _line(
          c,
          Offset(x, 0),
          Offset(x + 32 * math.cos(angle), 32 * math.sin(angle)),
          0xff7e8f88,
          1,
        );
      }
    }
    _line(c, const Offset(6, 0), foot, _stone, 3);
  }

  static void _musician(Canvas c) {
    _person(c, _pine);
    _oval(c, const Rect.fromLTWH(-31, -69, 43, 51), 0xffb88f5c);
    _oval(c, const Rect.fromLTWH(-24, -84, 30, 30), 0xffb88f5c);
    _line(c, const Offset(-10, -77), const Offset(39, -117), 0xff8c7657, 8);
    _oval(c, const Rect.fromLTWH(-18, -61, 13, 13), _ink);
    for (var i = 0; i < 3; i++) {
      _line(c, Offset(-13 + i * 2, -45), Offset(38 + i * 2, -116), _paper, .5);
    }
    _line(c, const Offset(-24, -77), const Offset(-5, -52), 0xffc99e7f, 7);
  }

  static void _head(Canvas c) {
    _oval(c, const Rect.fromLTWH(-17, -124, 34, 36), 0xffd1a684);
    c.drawCircle(const Offset(7, -109), 2, Paint()..color = const Color(_ink));
  }

  static void _person(Canvas c, int coat) {
    _box(c, const Rect.fromLTWH(-16, -32, 10, 76), _ink);
    _box(c, const Rect.fromLTWH(6, -32, 10, 76), _ink);
    _shape(
      c,
      _poly(const [
        Offset(-23, -87),
        Offset(23, -87),
        Offset(28, -29),
        Offset(-28, -29),
      ]),
      coat,
    );
    _head(c);
    _line(c, const Offset(-17, -123), const Offset(17, -123), _roof, 7);
    _line(c, const Offset(-20, -76), const Offset(-27, -41), coat, 8);
    _line(c, const Offset(20, -76), const Offset(27, -41), coat, 8);
  }

  static void _detailLine(
    Canvas c,
    Offset a,
    Offset b,
    int color, [
    double width = 1,
  ]) {
    c.drawLine(
      a,
      b,
      Paint()
        ..color = Color(color)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  static void _masonry(Canvas c, Rect wall, {double course = 13}) {
    c.save();
    c.clipRect(wall);
    for (var row = 0; row < wall.height / course; row++) {
      final y = wall.top + row * course;
      _detailLine(
        c,
        Offset(wall.left, y),
        Offset(wall.right, y),
        0x497b7569,
        .7,
      );
      for (var col = 0; col < wall.width / 26 + 1; col++) {
        final x = wall.left + col * 26 + (row.isEven ? 0 : 13);
        _detailLine(c, Offset(x, y), Offset(x, y + course), 0x397b7569, .6);
      }
    }
    c.restore();
  }

  static void _pane(Canvas c, double x, double y, double w, double h) {
    final at = Offset(x + w / 2, y + h / 2), r = math.max(w, h) * .8;
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = ui.Gradient.radial(at, r, [
          const Color(0x20ffd490),
          const Color(0x00ffd490),
        ]),
    );
    c.drawRect(
      Rect.fromLTWH(x + 1, y + 1, w - 2, h - 2),
      Paint()..color = const Color(0xffedc382),
    );
    _detailLine(
      c,
      Offset(x + w / 2, y),
      Offset(x + w / 2, y + h),
      0xff8c806f,
      .8,
    );
    _detailLine(
      c,
      Offset(x, y + h * .45),
      Offset(x + w, y + h * .45),
      0xffa39476,
      .8,
    );
  }

  static void _details(Canvas c, Size s, DenmarkPreset scene) {
    if (scene == DenmarkPreset.coast) {
      for (var i = 0; i < 22; i++) {
        final x = s.width * (.025 + i * .027),
            y = s.height * (.82 + (i % 3) * .008);
        _detailLine(
          c,
          Offset(x, y),
          Offset(x - 3, y - s.shortestSide * .018),
          0xff8a9474,
          1,
        );
        _detailLine(
          c,
          Offset(x, y),
          Offset(x + 4, y - s.shortestSide * .022),
          0xff9da17b,
          1,
        );
      }
    }
  }

  static void _illumination(
    Canvas c,
    Size s,
    DenmarkPreset scene,
    DenmarkTimeOfDay light,
  ) {
    if (!light.lampsOn) return;
    c.save();
    c.translate(s.width * .23, s.height * .73);
    c.scale(_unit(s));
    void gable(double x, double width, double height) {
      final rows = math.min(3, ((height - 33) / 34).floor() + 1);
      for (var row = 0; row < rows; row++) {
        for (var col = 0; col < 2; col++) {
          if ((row + col) % 3 != 0) {
            _pane(
              c,
              x + 8 + col * (width / 2),
              -height + 12 + row * 34,
              11,
              21,
            );
          }
        }
      }
    }

    switch (scene) {
      case DenmarkPreset.nyhavn:
        for (var i = 0; i < 6; i++) {
          gable(-193 + i * 66.0, 61, 143 + (i % 3) * 20.0);
        }
      case DenmarkPreset.roundTower:
        for (var i = 0; i < 5; i++) {
          _pane(c, -82, -263 + i * 47.0, 16, 29);
        }
        for (var i = 0; i < 4; i++) {
          if (i.isOdd) _pane(c, 44 + i * 34.0, -109, 16, 49);
        }
      case DenmarkPreset.amalienborg:
        for (var i = 0; i < 4; i++) {
          c.save();
          c.translate(i.isEven ? -119.0 : 119.0, i < 2 ? -127.0 : 6.0);
          c.scale(.67);
          for (var row = 0; row < 2; row++) {
            for (final j in [0, 1, 4, 5]) {
              _pane(c, -80 + j * 29.0, -75 + row * 37, 13, 26);
            }
          }
          c.restore();
        }
      case DenmarkPreset.coast:
        _pane(c, -22, -307, 44, 26);
        gable(67, 103, 71);
      case DenmarkPreset.cycling:
        for (var i = 0; i < 4; i++) {
          gable(-195 + i * 96.0, 85, 113 + (i % 2) * 34.0);
        }
      case DenmarkPreset.midsummer:
        gable(-190, 99, 114);
        gable(-70, 96, 143);
        gable(49, 121, 123);
      case DenmarkPreset.montage:
        break;
    }
    c.restore();
    if (scene != DenmarkPreset.coast) _lamps(c, s, light);
    if (scene == DenmarkPreset.nyhavn) {
      for (var i = 0; i < 8; i++) {
        final x = s.width * (.04 + i * .055);
        _detailLine(
          c,
          Offset(x, s.height * .78),
          Offset(x + s.width * .026, s.height * .78),
          0x77d5b382,
          1.7,
        );
        _detailLine(
          c,
          Offset(x + 3, s.height * .80),
          Offset(x + s.width * .018, s.height * .80),
          0x44d5b382,
          1,
        );
      }
    }
  }

  static void _lamps(Canvas c, Size s, DenmarkTimeOfDay light) {
    for (final x in [.045, .49]) {
      final bottom = Offset(s.width * x, s.height * .885),
          top = bottom - Offset(0, s.shortestSide * .145);
      final r = s.shortestSide * .065;
      c.drawCircle(
        top,
        r,
        Paint()
          ..shader = ui.Gradient.radial(top, r, [
            const Color(0x65ffd392),
            const Color(0x00ffd392),
          ]),
      );
      c.drawOval(
        Rect.fromCenter(center: bottom, width: r * 1.6, height: r * .18),
        Paint()..color = const Color(0x40f5c27b),
      );
      _detailLine(c, bottom, top, 0xff35454b, s.shortestSide * .003);
      final rect = Rect.fromCenter(
        center: top,
        width: s.shortestSide * .018,
        height: s.shortestSide * .024,
      );
      c.drawRect(rect, Paint()..color = const Color(0xffffdba0));
      c.drawRect(
        rect,
        Paint()
          ..color = const Color(0xff35454b)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      _detailLine(
        c,
        rect.topLeft - const Offset(2, 0),
        rect.topRight + const Offset(2, 0),
        0xff35454b,
        1.5,
      );
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    host.dispose();
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _boat.dispose();
    _bicycle.dispose();
  }
}
