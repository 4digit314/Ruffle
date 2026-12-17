import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/britain_theme.dart';
import '../application/scene_contract.dart';
import 'host_rig.dart';

const _ink = BritainColors.ink, _paper = BritainColors.paper;
const _stone = BritainColors.stone, _gold = BritainColors.gold;
const _red = BritainColors.red, _green = BritainColors.green;
const _water = BritainColors.water;

/// Original vector landmarks and actors. Six size-bound scenery pictures and
/// three reusable vehicle cut-outs; no retained frame or multi-size cache.
final class BritainArtwork {
  BritainArtwork() {
    _train = _record(_drawTrain);
    _car = _record(_drawCar);
    _boat = _record(_drawBoat);
  }
  final host = HostArtwork(britainContent[BritainPreset.westminster]!.skin);
  late final ui.Picture _train, _car, _boat;
  final _scenery = <BritainPreset, ui.Picture>{};
  final _effect = Paint();
  Size? _size;
  BritainTimeOfDay? _lighting;
  bool _disposed = false;
  int sceneryBuilds = 0;
  int get pictureCount => _scenery.length + (_disposed ? 0 : 3);
  int get approximatePictureBytes => _disposed
      ? 0
      : [
          ..._scenery.values,
          _train,
          _car,
          _boat,
        ].fold(0, (n, p) => n + p.approximateBytesUsed);
  Future<void> prepare() => host.prepare();

  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  void _prepareSize(Size size, BritainTimeOfDay lighting) {
    assert(!_disposed);
    if (_size == size && _lighting == lighting) return;
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _size = size;
    _lighting = lighting;
    for (final scene in britainLeaves) {
      _scenery[scene] = _record((c) => _background(c, size, scene, lighting));
      sceneryBuilds++;
    }
  }

  void paint(
    Canvas c,
    Size size,
    BritainPreset preset,
    SceneRole role,
    double seconds, {
    double? ambientSeconds,
    BritainTimeOfDay timeOfDay = BritainTimeOfDay.daylight,
  }) {
    if (size.isEmpty) return;
    _prepareSize(size, timeOfDay);
    final world = role == SceneRole.poster ? 0.0 : ambientSeconds ?? seconds;
    c.save();
    c.clipRect(Offset.zero & size);
    if (preset == BritainPreset.montage && role == SceneRole.poster) {
      // Separate postcards explicitly preserve geography and cultural identity.
      c.drawColor(const Color(_paper), BlendMode.src);
      final portrait = size.height > size.width;
      final columns = portrait ? 2 : 3;
      final card = Size(
        size.width * (portrait ? .43 : .29),
        size.height * (portrait ? .16 : .24),
      );
      for (var i = 0; i < britainLeaves.length; i++) {
        c.save();
        c.translate(
          size.width * (.04 + (i % columns) * (portrait ? .49 : .32)),
          size.height * (.05 + (i ~/ columns) * (portrait ? .19 : .31)),
        );
        c.clipRect(Offset.zero & card);
        // Recompose each postcard at its own aspect ratio rather than
        // squeezing a tall viewport or letting vehicles escape its border.
        _background(c, card, britainLeaves[i], timeOfDay);
        if (britainLeaves[i] == BritainPreset.stately) {
          c.save();
          c.translate(card.width * .40, card.height * .69);
          c.scale(card.shortestSide / 1250);
          c.drawPicture(_train);
          c.restore();
        }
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
      final story = britainMoment(preset, world);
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
    // One approved rig. Entry/exit intentionally occludes it only in the
    // stately-house ambient story; finite roles/posters retain the visible host.
    c.save();
    c.translate(
      britainHostShift(preset, role, seconds) * size.shortestSide / 1050,
      0,
    );
    paintHost(
      c,
      size,
      host,
      britainPose(preset, role, seconds),
      geometry: britainContent[preset]!.geometry,
    );
    c.restore();
    if (role == SceneRole.celebration) {
      final p = (seconds / 3).clamp(0.0, 1.0);
      for (var i = 0; i < 12; i++) {
        final angle = i * math.pi / 6;
        final r = size.shortestSide * (.025 + .04 * math.sin(p * math.pi));
        final at = Offset(
          size.width * .80 + math.cos(angle) * r,
          size.height * .64 + math.sin(angle) * r,
        );
        c.drawLine(
          at,
          at + Offset(math.cos(angle), math.sin(angle)) * 4,
          _effect
            ..color = const Color(_gold)
            ..strokeWidth = 1.5,
        );
      }
    }
    c.restore();
  }

  void _scene(Canvas c, Size s, BritainPreset scene, double t) {
    c.drawPicture(_scenery[scene]!);
    // Clouds follow an analytical 60-second loop and fade near the edges.
    for (var i = 0; i < 3; i++) {
      final p =
          (t / 60 + i / 3 + britainContent[scene]!.seeds.overlay % 19 / 19) % 1;
      final alpha = math.sin(p * math.pi) * .17;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(s.width * p, s.height * (.12 + i * .025)),
          width: s.shortestSide * .18,
          height: s.shortestSide * .023,
        ),
        _effect..color = Color.fromRGBO(255, 255, 255, alpha),
      );
    }
    if (scene == BritainPreset.westminster ||
        scene == BritainPreset.towerBridge) {
      final p = (t / 60 + .15) % 1;
      c.save();
      c.translate(s.width * (-.13 + p * 1.26), s.height * .825);
      c.scale(s.shortestSide / 950);
      c.drawPicture(_boat);
      c.restore();
      final stroke = Paint()
        ..color = const Color(0x447cb6bd)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      for (var i = 0; i < 6; i++) {
        final x = s.width * (.06 + i * .16);
        c.drawLine(
          Offset(x, s.height * (.85 + .003 * math.sin(t * math.pi / 5 + i))),
          Offset(x + s.width * .09, s.height * .85),
          stroke,
        );
      }
    }
    if (scene == BritainPreset.stately) {
      final p = ((t - 18) / 8).clamp(0.0, 1.0);
      // Return from offscreen before wrap, meeting the parked start frame
      // with zero speed. The car must not pop back into view at time zero.
      final arrival = ((t - 54) / 6).clamp(0.0, 1.0);
      final arrivalEase = arrival * arrival * (3 - 2 * arrival);
      if (t <= 26 || t >= 54) {
        c.save();
        c.translate(
          s.width *
              (t >= 54
                  ? .86 + .35 * (1 - arrivalEase)
                  : .86 +
                        p * .35 -
                        (t >= 10 && t < 14
                            ? .42 * math.sin((t - 10) / 4 * math.pi)
                            : 0)),
          s.height * .82,
        );
        c.scale(s.shortestSide / 1050);
        c.drawPicture(_car);
        c.restore();
      }
      // A distant rail line, independent from foreground car/door host actions.
      final train = (t / 60 + .05) % 1;
      c.save();
      c.translate(s.width * (-.55 + train * 2.1), s.height * .685);
      c.scale(s.shortestSide / 1250);
      c.drawPicture(_train);
      c.restore();
    }
    if (scene == BritainPreset.edinburgh || scene == BritainPreset.wales) {
      // Restrained live hands; instrument designs and dress remain scene-local.
      c.save();
      c.translate(s.width * .93, s.height * .78);
      c.scale(s.shortestSide / 850);
      final hand = math.sin(t * math.pi / 3) * 2;
      final stroke = Paint()
        ..color = const Color(0xffc39979)
        ..strokeWidth = 5;
      c.drawLine(const Offset(-10, -63), Offset(-34, -56 + hand), stroke);
      c.drawLine(const Offset(12, -62), Offset(-23, -39 - hand), stroke);
      c.restore();
    }
  }

  static void _background(
    Canvas c,
    Size s,
    BritainPreset scene,
    BritainTimeOfDay lighting,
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
    final river =
        scene == BritainPreset.westminster ||
        scene == BritainPreset.towerBridge;
    c.drawRect(
      Rect.fromLTWH(0, s.height * .72, s.width, s.height * .28),
      Paint()..color = Color(river ? _water : 0xffc3c6a9),
    );
    c.drawRect(
      Rect.fromLTWH(0, s.height * .85, s.width, s.height * .15),
      Paint()..color = const Color(0xffcfbea3),
    );
    // Landscape/portrait foreground anchors, no central crop or letterboxing.
    _at(
      c,
      s,
      .23,
      .73,
      math.min(1, (s.width * .44 / 500) / (s.shortestSide / 700)),
      (c) => _landmark(c, scene),
    );
    if (scene == BritainPreset.stately) {
      // A connected low entrance wing lets the host enter the house itself.
      _box(
        c,
        Rect.fromLTWH(
          s.width * .39,
          s.height * .735,
          s.width * .47,
          s.height * .045,
        ),
        _stone,
      );
      for (var i = 0; i < 10; i++) {
        final x = s.width * (.41 + i * .043);
        _line(
          c,
          Offset(x, s.height * .735),
          Offset(x, s.height * .78),
          _paper,
          3,
        );
      }
      _at(c, s, .86, .78, .7, _entranceWing);
      c.drawLine(
        Offset.zero.translate(0, s.height * .69),
        Offset(s.width, s.height * .69),
        Paint()
          ..color = const Color(0xff697579)
          ..strokeWidth = 2,
      );
    }
    if (scene == BritainPreset.edinburgh || scene == BritainPreset.wales) {
      for (var i = 0; i < 8; i++) {
        final x = s.width * (.72 + i * .035);
        final y = s.height * (.59 + .018 * math.sin(i / 7 * math.pi));
        c.drawPath(
          Path()..addPolygon([
            Offset(x, y),
            Offset(x + 8, y + 2),
            Offset(x + 4, y + 12),
          ], true),
          Paint()..color = Color(i.isEven ? _red : _gold),
        );
      }
    }
    _at(c, s, .93, .78, .82, (c) {
      _person(
        c,
        scene == BritainPreset.edinburgh ? _green : _red,
        kilt: scene == BritainPreset.edinburgh,
      );
      if (scene == BritainPreset.edinburgh) {
        _bagpipes(c);
      }
      if (scene == BritainPreset.wales) {
        _harp(c);
      }
    });
    if (scene == BritainPreset.stPauls) {
      _at(c, s, .11, .83, .5, (c) => _person(c, _green));
      _at(c, s, .54, .82, .45, (c) => _person(c, _red));
    }
    _details(c, s, scene);
    c.restore();
    _illumination(c, s, scene, lighting);
  }

  static void _sky(Canvas c, Size s, BritainTimeOfDay lighting) {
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
    if (lighting == BritainTimeOfDay.daylight ||
        lighting == BritainTimeOfDay.sunset) {
      final center = Offset(
        s.width * .66,
        s.height * (lighting == BritainTimeOfDay.sunset ? .58 : .22),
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
        ..color = const Color(0x33293a44)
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
    double h = 21,
  ]) {
    _box(c, Rect.fromLTWH(x, y, w, h), 0xff667c80);
    _line(c, Offset(x + w / 2, y), Offset(x + w / 2, y + h), _paper, 1);
  }

  static void _landmark(Canvas c, BritainPreset scene) {
    switch (scene) {
      case BritainPreset.westminster:
        _westminster(c);
      case BritainPreset.stPauls:
        _stPauls(c);
      case BritainPreset.towerBridge:
        _bridge(c);
      case BritainPreset.stately:
        _stately(c);
      case BritainPreset.edinburgh:
        _edinburgh(c);
      case BritainPreset.wales:
        _castle(c);
      case BritainPreset.montage:
        throw ArgumentError('montage is a postcard composition');
    }
  }

  static void _westminster(Canvas c) {
    _box(c, const Rect.fromLTWH(-130, -112, 305, 112), _stone);
    _masonry(c, const Rect.fromLTWH(-130, -112, 305, 112));
    for (var i = 0; i < 15; i++) {
      final x = -122 + i * 20.0;
      _window(c, x, -86, 9, 47);
      _line(c, Offset(x, -112), Offset(x, -138), _ink, 2);
      _shape(
        c,
        _poly([Offset(x - 4, -126), Offset(x + 3, -145), Offset(x + 10, -126)]),
        _stone,
      );
    }
    _box(c, const Rect.fromLTWH(-84, -298, 68, 298), 0xffc4ac7f);
    for (final x in [-87.0, -20.0]) {
      _box(c, Rect.fromLTWH(x, -307, 8, 309), 0xffa99370);
    }
    _box(c, const Rect.fromLTWH(-87, -293, 74, 64), 0xffc9b17d);
    _oval(c, const Rect.fromLTWH(-77, -284, 54, 54), _paper);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      _line(
        c,
        Offset(-50 + math.cos(a) * 21, -257 + math.sin(a) * 21),
        Offset(-50 + math.cos(a) * 24, -257 + math.sin(a) * 24),
        _ink,
        1.4,
      );
    }
    _line(c, const Offset(-50, -257), const Offset(-50, -274), _ink, 2);
    _line(c, const Offset(-50, -257), const Offset(-36, -249), _ink, 2);
    for (var i = 0; i < 4; i++) {
      _window(c, -72 + i * 13, -214, 7, 82);
    }
    _shape(
      c,
      _poly(const [
        Offset(-89, -300),
        Offset(-78, -316),
        Offset(-22, -316),
        Offset(-11, -300),
      ]),
      _gold,
    );
    _shape(
      c,
      _poly(const [Offset(-77, -316), Offset(-50, -375), Offset(-23, -316)]),
      0xff4d6968,
    );
    _box(c, const Rect.fromLTWH(-60, -355, 20, 20), _stone);
    _line(c, const Offset(-50, -375), const Offset(-50, -393), _ink, 2);
    _line(c, const Offset(-83, -67), const Offset(-17, -67), _gold, 3);

    // Gothic tracery, carved bands, corner pinnacles and clock tracery.
    for (var i = 0; i < 15; i++) {
      final x = -122 + i * 20.0;
      _detailLine(
        c,
        Offset(x + 4.5, -84),
        Offset(x + 4.5, -42),
        0xffd9c8a4,
        .8,
      );
      _detailLine(c, Offset(x - 3, -32), Offset(x + 12, -32), 0xffe6d4ad, 2);
      for (final dx in [-3.0, 12.0]) {
        _detailLine(
          c,
          Offset(x + dx, -111),
          Offset(x + dx, -12),
          0xffcbb893,
          1.3,
        );
      }
      _detailLine(c, Offset(x, -124), Offset(x + 6, -135), 0xfff0dcb0, .8);
    }
    for (final y in [-224.0, -126.0, -116.0, -70.0, -15.0]) {
      _detailLine(c, Offset(-83, y), Offset(-17, y), 0xffe3cda0, 3);
      for (var i = 0; i < 10; i++) {
        _detailLine(
          c,
          Offset(-80 + i * 6.4, y + 3),
          Offset(-80 + i * 6.4, y + 6),
          0xff8b7b63,
          .7,
        );
      }
    }
    for (final x in [-86.0, -20.0]) {
      _detailLine(c, Offset(x, -307), Offset(x, -335), 0xffbda47a, 3);
      _detailLine(c, Offset(x - 4, -320), Offset(x, -335), _ink, 1);
      _detailLine(c, Offset(x + 4, -320), Offset(x, -335), _ink, 1);
    }
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30;
      _detailLine(
        c,
        Offset(-50 + math.cos(a) * 25, -257 + math.sin(a) * 25),
        Offset(-50 + math.cos(a) * 26, -257 + math.sin(a) * 26),
        0xff8c774d,
        .65,
      );
    }
    for (var i = 0; i < 6; i++) {
      final x = -72 + i * 9.0;
      _detailLine(
        c,
        Offset(x, -316),
        Offset(-50 + (x + 50) * .5, -352),
        0xff8d9d97,
        1,
      );
    }
  }

  static void _stPauls(Canvas c) {
    _box(c, const Rect.fromLTWH(-141, -118, 282, 118), 0xffc8c0ab);
    _masonry(c, const Rect.fromLTWH(-141, -118, 282, 118));
    _box(c, const Rect.fromLTWH(-70, -174, 140, 56), _stone);
    for (var i = 0; i < 9; i++) {
      _window(c, -61 + i * 14, -164, 7, 34);
    }
    final dome = Path()
      ..moveTo(-78, -177)
      ..cubicTo(-78, -277, 78, -277, 78, -177)
      ..close();
    _shape(c, dome, 0xff778d8d);
    for (final x in [-45.0, -22.0, 0.0, 22.0, 45.0]) {
      c.drawPath(
        Path()
          ..moveTo(x * .28, -249)
          ..quadraticBezierTo(x, -220, x * 1.35, -177),
        Paint()
          ..color = const Color(_ink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    _box(c, const Rect.fromLTWH(-16, -285, 32, 31), _stone);
    _oval(c, const Rect.fromLTWH(-12, -300, 24, 20), _gold);
    _line(c, const Offset(0, -300), const Offset(0, -323), _ink, 3);
    _line(c, const Offset(-8, -316), const Offset(8, -316), _ink, 2);
    for (final x in [-130.0, 96.0]) {
      _box(c, Rect.fromLTWH(x, -176, 34, 73), _stone);
      _shape(
        c,
        Path()
          ..moveTo(x - 4, -176)
          ..cubicTo(x - 4, -194, x + 17, -194, x + 17, -212)
          ..cubicTo(x + 17, -194, x + 38, -194, x + 38, -176)
          ..close(),
        0xff78908c,
      );
      _oval(c, Rect.fromLTWH(x + 13, -221, 8, 12), _gold);
      _oval(c, Rect.fromLTWH(x + 6, -164, 22, 22), _paper);
      _line(c, Offset(x + 17, -153), Offset(x + 17, -161), _ink, 1);
      _line(c, Offset(x + 17, -153), Offset(x + 22, -150), _ink, 1);
    }
    _shape(
      c,
      _poly(const [Offset(-104, -111), Offset(0, -158), Offset(104, -111)]),
      0xffd7cdb5,
    );
    for (var i = 0; i < 6; i++) {
      final x = -87 + i * 32.0;
      _box(c, Rect.fromLTWH(x, -106, 10, 99), _paper);
      _line(c, Offset(x - 3, -106), Offset(x + 13, -106), _ink, 3);
    }
    _box(c, const Rect.fromLTWH(-22, -60, 44, 60), 0xff596c6d);
    for (var i = 0; i < 3; i++) {
      _box(
        c,
        Rect.fromLTWH(-150 - i * 5, 5 + i * 7, 300 + i * 10, 7),
        0xffc1b6a0,
      );
    }

    // Drum colonnade, whispering-gallery rail, lead courses and portico capitals.
    for (var i = 0; i < 14; i++) {
      final x = -72 + i * 11.0;
      _detailLine(c, Offset(x, -174), Offset(x, -181), 0xffddd8bf, 1.2);
    }
    for (final y in [-177.0, -124.0]) {
      _detailLine(c, Offset(-79, y), Offset(79, y), 0xffdfd6bd, 3);
    }
    for (var i = 0; i < 7; i++) {
      final x = -60 + i * 20.0;
      _detailLine(c, Offset(x * .25, -250), Offset(x, -180), 0x4478807b, .8);
    }
    for (var i = 0; i < 6; i++) {
      final x = -87 + i * 32.0;
      for (final dx in [1.5, 4.0, 7.0]) {
        _detailLine(
          c,
          Offset(x + dx, -99),
          Offset(x + dx, -9),
          0xffc0bba9,
          .65,
        );
      }
      for (final dx in [-3.0, 5.0, 13.0]) {
        _detailLine(
          c,
          Offset(x + 5, -107),
          Offset(x + dx, -114),
          0xffa89f89,
          .8,
        );
      }
    }
    for (var i = 0; i < 9; i++) {
      _detailLine(
        c,
        Offset(-64 + i * 16.0, -121),
        Offset(-59 + i * 16.0, -132),
        0xffaea68e,
        1,
      );
    }
  }

  static void _bridge(Canvas c) {
    for (final x in [-112.0, 100.0]) {
      _box(c, Rect.fromLTWH(x - 30, -210, 60, 220), _stone);
      _box(c, Rect.fromLTWH(x - 37, -174, 74, 20), 0xffb3a78e);
      for (final dx in [-34.0, 26.0]) {
        _box(c, Rect.fromLTWH(x + dx, -225, 8, 235), 0xffc3b79b);
        _shape(
          c,
          _poly([
            Offset(x + dx - 5, -225),
            Offset(x + dx + 4, -247),
            Offset(x + dx + 13, -225),
          ]),
          0xff596e77,
        );
      }
      _shape(
        c,
        _poly([Offset(x - 24, -211), Offset(x, -254), Offset(x + 24, -211)]),
        0xff596e77,
      );
      _window(c, x - 13, -182, 26, 47);
      _window(c, x - 14, -104, 28, 42);
      _shape(
        c,
        Path()
          ..moveTo(x - 17, 8)
          ..lineTo(x - 17, -39)
          ..quadraticBezierTo(x, -65, x + 17, -39)
          ..lineTo(x + 17, 8)
          ..close(),
        _water,
      );
    }
    _box(c, const Rect.fromLTWH(-92, -170, 170, 15), 0xff56889b);
    _box(c, const Rect.fromLTWH(-180, -14, 360, 14), 0xff4f7d8e);
    for (var i = 0; i < 10; i++) {
      _line(c, Offset(-88 + i * 18, -168), Offset(-88 + i * 18, -155), _ink, 1);
    }
    for (final side in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(side * 220, -35)
          ..quadraticBezierTo(side * 150, -65, side * 110, -170),
        Paint()
          ..color = const Color(0xff508b9c)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
      for (var i = 0; i < 4; i++) {
        final x = side * (130 + i * 22);
        _line(c, Offset(x, -14), Offset(x, -110 + i * 22), 0xff719bab, 2);
      }
    }

    for (final x in [-112.0, 100.0]) {
      for (final y in [-132.0, -115.0, -60.0, -46.0]) {
        _detailLine(c, Offset(x - 29, y), Offset(x + 29, y), 0xffe0d1b3, 2);
      }
      for (var row = 0; row < 11; row++) {
        final y = -201 + row * 18.0;
        for (final dx in [-27.0, 20.0]) {
          _detailLine(
            c,
            Offset(x + dx, y),
            Offset(x + dx + 6, y),
            0xffa39980,
            .7,
          );
        }
      }
      _detailLine(c, Offset(x - 36, 11), Offset(x + 36, 11), 0xffb2a58a, 7);
    }
    for (var i = 0; i < 9; i++) {
      final x = -90 + i * 19.0;
      _detailLine(c, Offset(x, -168), Offset(x + 17, -155), 0xffd5e0dc, 1.2);
      _detailLine(c, Offset(x, -155), Offset(x + 17, -168), 0xff8db5be, 1);
    }
    for (var i = 0; i < 31; i++) {
      final x = -178 + i * 11.8;
      _detailLine(c, Offset(x, -17), Offset(x, -28), 0xff507784, .8);
    }
    _detailLine(
      c,
      const Offset(-180, -29),
      const Offset(180, -29),
      0xff9cb9be,
      1.2,
    );
    _detailLine(c, const Offset(-88, -2), const Offset(78, -2), 0xffc7cfbc, 1);
  }

  static void _stately(Canvas c) {
    // Generic English Palladian-style house, not a named estate or copied facade.
    _box(c, const Rect.fromLTWH(-150, -123, 300, 123), 0xffc7b394);
    _masonry(c, const Rect.fromLTWH(-150, -123, 300, 123));
    _box(c, const Rect.fromLTWH(-73, -166, 146, 166), 0xffd2c2a5);
    _shape(
      c,
      _poly(const [Offset(-86, -166), Offset(0, -213), Offset(86, -166)]),
      _stone,
    );
    _box(c, const Rect.fromLTWH(-159, -134, 318, 12), 0xff728181);
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 10; col++) {
        _window(c, -139 + col * 28, -108 + row * 52, 14, 29);
      }
    }
    for (final x in [-60.0, -26.0, 18.0, 52.0]) {
      _box(c, Rect.fromLTWH(x, -151, 8, 151), _paper);
    }
    _box(c, const Rect.fromLTWH(-13, -49, 26, 49), 0xff665949);
    for (var i = 0; i < 3; i++) {
      _box(c, Rect.fromLTWH(-80 - i * 7, 5 + i * 8, 160 + i * 14, 8), _stone);
    }
    for (final x in [-178.0, 175.0]) {
      _box(c, Rect.fromLTWH(x - 4, -45, 8, 53), 0xff77674c);
      _oval(c, Rect.fromLTWH(x - 26, -109, 52, 80), _green);
    }

    for (final y in [-114.0, -68.0, -15.0]) {
      _detailLine(c, Offset(-149, y), Offset(149, y), 0xffe5d7bc, 2.4);
    }
    for (var i = 0; i < 10; i++) {
      final x = -139 + i * 28.0;
      _detailLine(
        c,
        Offset(x - 2, -112),
        Offset(x + 16, -112),
        0xff8c8a7b,
        1.6,
      );
    }
    for (var i = 0; i < 6; i++) {
      _detailLine(
        c,
        Offset(-71 + i * 25.0, -170),
        Offset(-61 + i * 25.0, -186),
        0xffbbb49d,
        1,
      );
    }
    for (var i = 0; i < 4; i++) {
      final x = -170 + i * 113.0;
      _detailLine(c, Offset(x, 32), Offset(x + 41, 32), 0xff6e8367, 5);
      for (var j = 0; j < 4; j++) {
        c.drawCircle(
          Offset(x + 5 + j * 9, 28),
          2,
          Paint()..color = const Color(0xffb49080),
        );
      }
    }
  }

  static void _entranceWing(Canvas c) {
    _box(c, const Rect.fromLTWH(-45, -190, 90, 190), _stone);
    _shape(
      c,
      _poly(const [Offset(-56, -190), Offset(0, -235), Offset(56, -190)]),
      0xff667976,
    );
    _shape(
      c,
      Path()
        ..moveTo(-22, 0)
        ..lineTo(-22, -102)
        ..quadraticBezierTo(0, -139, 22, -102)
        ..lineTo(22, 0)
        ..close(),
      0xff4b554e,
    );
    _window(c, -32, -166, 20, 24);
    _window(c, 14, -166, 20, 24);
  }

  static void _edinburgh(Canvas c) {
    // Rock, palace/gabled hall and curved battery: an original compressed
    // postcard of the castle complex, not a measured facade or a single keep.
    _shape(
      c,
      _poly(const [
        Offset(-177, 7),
        Offset(-155, -95),
        Offset(-93, -123),
        Offset(-67, -154),
        Offset(54, -139),
        Offset(142, -106),
        Offset(180, 7),
      ]),
      0xff7c8580,
    );
    for (var i = 0; i < 9; i++) {
      _line(
        c,
        Offset(-145 + i * 33, -80),
        Offset(-124 + i * 31, 0),
        0xff9faaa0,
        2,
      );
    }
    _box(c, const Rect.fromLTWH(-134, -227, 148, 106), 0xffb5aa92);
    _masonry(c, const Rect.fromLTWH(-134, -227, 148, 106));
    _shape(
      c,
      _poly(const [
        Offset(-144, -227),
        Offset(-120, -252),
        Offset(-22, -252),
        Offset(24, -227),
      ]),
      0xff966950,
    );
    _box(c, const Rect.fromLTWH(-128, -273, 13, 39), _stone);
    _box(c, const Rect.fromLTWH(-37, -276, 13, 40), _stone);
    for (var i = 0; i < 6; i++) {
      _window(c, -122 + i * 23, -214, 10, 24);
    }
    for (var i = 0; i < 6; i++) {
      _window(c, -122 + i * 23, -170, 10, 24);
    }
    _box(c, const Rect.fromLTWH(3, -258, 68, 124), 0xffb9aa8e);
    _shape(
      c,
      _poly(const [Offset(-3, -258), Offset(34, -288), Offset(78, -258)]),
      0xff6d7978,
    );
    for (var i = 0; i < 3; i++) {
      _window(c, 12 + i * 17, -237, 9, 22);
    }
    final battery = Path()
      ..moveTo(-22, -154)
      ..quadraticBezierTo(75, -198, 145, -145)
      ..lineTo(145, -91)
      ..quadraticBezierTo(65, -119, -22, -100)
      ..close();
    _shape(c, battery, 0xffa99a82);
    for (var i = 0; i < 8; i++) {
      final x = -10 + i * 20.0, y = -158 - 14 * math.sin(i / 7 * math.pi);
      _box(c, Rect.fromLTWH(x, y, 13, 13), _stone);
    }
    _line(c, const Offset(37, -288), const Offset(37, -329), _ink, 2);
    _shape(
      c,
      _poly(const [Offset(37, -329), Offset(78, -324), Offset(37, -310)]),
      0xff527b8b,
    );
    _line(c, const Offset(39, -326), const Offset(69, -315), _paper, 2);
    _line(c, const Offset(39, -313), const Offset(69, -324), _paper, 2);

    for (var i = 0; i < 11; i++) {
      final x = -126 + i * 13.0;
      _detailLine(c, Offset(x, -229), Offset(x + 7, -248), 0xffb08b73, .8);
    }
    for (var row = 0; row < 3; row++) {
      final y = -143 + row * 12.0;
      _detailLine(c, Offset(-15, y), Offset(138, y - 7), 0xff8b8877, .7);
    }
    for (var i = 0; i < 14; i++) {
      final x = -155 + i * 23.0;
      _detailLine(
        c,
        Offset(x, -37 - i % 3 * 13),
        Offset(x + 13, -12 - i % 4 * 11),
        0xff65736e,
        1.2,
      );
    }
  }

  static void _castle(Canvas c) {
    // Generic Welsh medieval castle; not an invented named landmark location.
    _box(c, const Rect.fromLTWH(-136, -135, 272, 135), 0xffaaa994);
    _masonry(c, const Rect.fromLTWH(-136, -135, 272, 135));
    for (final x in [-135.0, 90.0]) {
      _box(c, Rect.fromLTWH(x, -215, 52, 220), 0xffb8b39c);
      for (var i = 0; i < 3; i++) {
        _box(c, Rect.fromLTWH(x - 3 + i * 21, -230, 16, 24), _stone);
      }
      _window(c, x + 20, -188, 10, 37);
      _line(c, Offset(x + 3, -56), Offset(x + 49, -56), 0xff8a8b7b, 2);
    }
    for (var i = 0; i < 10; i++) {
      _box(c, Rect.fromLTWH(-130 + i * 27, -151, 17, 21), _stone);
    }
    _shape(
      c,
      Path()
        ..moveTo(-28, 0)
        ..lineTo(-28, -65)
        ..quadraticBezierTo(0, -105, 28, -65)
        ..lineTo(28, 0)
        ..close(),
      0xff536c64,
    );
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 7; col++) {
        _line(
          c,
          Offset(-125 + col * 39, -116 + row * 31),
          Offset(-104 + col * 39, -116 + row * 31),
          0xff969984,
          1,
        );
      }
    }
    _line(c, const Offset(-108, -230), const Offset(-108, -271), _ink, 2);
    _shape(
      c,
      _poly(const [Offset(-108, -270), Offset(-69, -266), Offset(-108, -254)]),
      _red,
    );
    for (var i = 0; i < 6; i++) {
      _oval(c, Rect.fromLTWH(-163 + i * 58, 17, 11, 8), _gold);
      _line(c, Offset(-158 + i * 58, 24), Offset(-158 + i * 58, 43), _green, 2);
    }

    for (final x in [-135.0, 90.0]) {
      for (var row = 0; row < 12; row++) {
        final y = -204 + row * 17.0;
        _detailLine(c, Offset(x + 1, y), Offset(x + 50, y), 0xffa59f89, .7);
      }
      _detailLine(c, Offset(x + 3, -220), Offset(x + 49, -220), 0xffe1d5b9, 2);
    }
    for (var i = 0; i < 7; i++) {
      _detailLine(
        c,
        Offset(-23 + i * 7.0, -57),
        Offset(-23 + i * 7.0, 0),
        0xffa9a48b,
        1.2,
      );
    }
    for (final y in [-54.0, -37.0, -20.0]) {
      _detailLine(c, Offset(-24, y), Offset(24, y), 0xff8a8b76, 1);
    }
    _detailLine(c, const Offset(-38, 6), const Offset(38, 6), 0xffc9c1a8, 5);
  }

  static void _person(Canvas c, int coat, {bool kilt = false}) {
    _box(c, const Rect.fromLTWH(-16, -30, 10, 74), _ink);
    _box(c, const Rect.fromLTWH(6, -30, 10, 74), _ink);
    if (kilt) {
      _shape(
        c,
        _poly(const [
          Offset(-22, -31),
          Offset(23, -31),
          Offset(30, 10),
          Offset(-29, 10),
        ]),
        _green,
      );
      // Invented plaid: no named clan/regimental tartan or affiliation.
      for (var i = 0; i < 5; i++) {
        _line(c, Offset(-23 + i * 10, -27), Offset(-27 + i * 13, 8), _red, 2);
      }
      _line(c, const Offset(-24, -14), const Offset(25, -14), _gold, 2);
      _oval(c, const Rect.fromLTWH(-8, -21, 16, 20), 0xff796755);
    }
    _shape(
      c,
      _poly(const [
        Offset(-23, -82),
        Offset(23, -82),
        Offset(28, -29),
        Offset(-28, -29),
      ]),
      coat,
    );
    _oval(c, const Rect.fromLTWH(-17, -119, 34, 37), 0xffd0a181);
    _box(c, const Rect.fromLTWH(-19, -121, 38, 10), kilt ? _ink : coat);
    _line(c, const Offset(0, -78), const Offset(0, -33), _gold, 1.5);
    c.drawCircle(const Offset(7, -103), 2, Paint()..color = const Color(_ink));
  }

  static void _bagpipes(Canvas c) {
    _oval(c, const Rect.fromLTWH(-39, -78, 29, 25), 0xff6b775c);
    for (var i = 0; i < 3; i++) {
      _line(
        c,
        Offset(-24 + i * 8, -76),
        Offset(-39 + i * 8, -136 - i * 7),
        _ink,
        4,
      );
      _oval(c, Rect.fromLTWH(-43 + i * 8, -141 - i * 7, 8, 9), _gold);
    }
    _line(c, const Offset(-14, -78), const Offset(-2, -106), _ink, 3);
    _line(c, const Offset(-30, -58), const Offset(-39, -21), _ink, 3);
  }

  static void _harp(Canvas c) {
    // Triple rows suggested by staggered strings; not a recording or score.
    final frame = Path()
      ..moveTo(-57, 30)
      ..lineTo(-80, -111)
      ..cubicTo(-55, -125, -31, -77, -14, -101)
      ..lineTo(-24, 28)
      ..close();
    _shape(c, frame, 0xffcba66a, 3);
    _shape(
      c,
      _poly(const [
        Offset(-67, -101),
        Offset(-28, -87),
        Offset(-33, 17),
        Offset(-50, 17),
      ]),
      _paper,
      1,
    );
    for (var i = 0; i < 8; i++) {
      _line(
        c,
        Offset(-64 + i * 4, -97 + i * 1.5),
        Offset(-49 + i * 2, 16),
        i % 3 == 0 ? _red : 0xff9e8c67,
        .8,
      );
    }
    _box(c, const Rect.fromLTWH(-61, 26, 45, 7), _gold);
  }

  static void _drawCar(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-84, -20),
        Offset(-53, -27),
        Offset(-31, -61),
        Offset(35, -61),
        Offset(61, -27),
        Offset(85, -18),
        Offset(85, 10),
        Offset(-84, 10),
      ]),
      0xff6a8880,
    );
    _shape(
      c,
      _poly(const [
        Offset(-43, -28),
        Offset(-26, -52),
        Offset(28, -52),
        Offset(46, -28),
      ]),
      0xffbecdc8,
    );
    _line(c, const Offset(3, -53), const Offset(3, -27), _ink);
    for (final x in [-52.0, 51.0]) {
      _oval(c, Rect.fromLTWH(x - 15, -2, 30, 30), _ink);
      _oval(c, Rect.fromLTWH(x - 7, 6, 14, 14), _stone);
    }
  }

  static void _drawTrain(Canvas c) {
    for (var j = 0; j < 3; j++) {
      final x = j * 103.0;
      _box(c, Rect.fromLTWH(x, -55, 97, 48), j == 0 ? _green : 0xff96665a);
      _box(c, Rect.fromLTWH(x - 2, -61, 101, 8), _ink);
      for (var i = 0; i < 4; i++) {
        _window(c, x + 8 + i * 22, -46, 14, 20);
      }
      for (final wheel in [17.0, 76.0]) {
        _oval(c, Rect.fromLTWH(x + wheel - 7, -11, 14, 14), _ink);
      }
    }
  }

  static void _drawBoat(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-72, -7),
        Offset(78, -7),
        Offset(52, 13),
        Offset(-55, 13),
      ]),
      _red,
    );
    _box(c, const Rect.fromLTWH(-43, -32, 87, 24), _paper);
    for (var i = 0; i < 5; i++) {
      _window(c, -36 + i * 16, -27, 10, 10);
    }
    _line(c, const Offset(-45, -34), const Offset(48, -34), _ink, 3);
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

  static void _details(Canvas c, Size s, BritainPreset scene) {
    // Bank paving and reflections stay below the shared quiet area.
    if (scene == BritainPreset.westminster ||
        scene == BritainPreset.towerBridge) {
      for (var i = 0; i < 9; i++) {
        final x = s.width * (.045 + i * .055);
        _detailLine(
          c,
          Offset(x, s.height * .75),
          Offset(x + s.width * .025, s.height * .75),
          0x4498bdc2,
          1,
        );
      }
    }
  }

  static void _illumination(
    Canvas c,
    Size s,
    BritainPreset scene,
    BritainTimeOfDay light,
  ) {
    if (!light.lampsOn) return;
    c.save();
    c.translate(s.width * .23, s.height * .73);
    c.scale(math.min(s.shortestSide / 700, s.width * .44 / 500));
    switch (scene) {
      case BritainPreset.westminster:
        // Clock face remains legible; hands are redrawn above its warm wash.
        c.drawCircle(
          const Offset(-50, -257),
          26,
          Paint()..color = const Color(0xfff0d69b),
        );
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          _detailLine(
            c,
            Offset(-50 + math.cos(a) * 21, -257 + math.sin(a) * 21),
            Offset(-50 + math.cos(a) * 24, -257 + math.sin(a) * 24),
            _ink,
            1,
          );
        }
        _detailLine(
          c,
          const Offset(-50, -257),
          const Offset(-50, -274),
          _ink,
          2,
        );
        _detailLine(
          c,
          const Offset(-50, -257),
          const Offset(-36, -249),
          _ink,
          2,
        );
        for (var i = 0; i < 15; i++) {
          if (i % 3 != 0) _pane(c, -122 + i * 20.0, -86, 9, 47);
        }
      case BritainPreset.stPauls:
        for (var i = 0; i < 9; i++) {
          if (i % 3 == 0) _pane(c, -61 + i * 14.0, -164, 7, 34);
        }
      case BritainPreset.towerBridge:
        for (final x in [-112.0, 100.0]) {
          _pane(c, x - 13, -182, 26, 47);
        }
        _detailLine(
          c,
          const Offset(-91, -169),
          const Offset(79, -169),
          0xffe8c78b,
          1.8,
        );
      case BritainPreset.stately:
        for (var row = 0; row < 2; row++) {
          for (final i in [0, 1, 2, 7, 8, 9]) {
            _pane(c, -139 + i * 28.0, -108 + row * 52, 14, 29);
          }
        }
      case BritainPreset.edinburgh:
        for (var i = 0; i < 6; i++) {
          if (i.isEven) _pane(c, -122 + i * 23.0, -214, 10, 24);
        }
      case BritainPreset.wales:
        for (final x in [-135.0, 90.0]) {
          _pane(c, x + 20, -188, 10, 37);
        }
      case BritainPreset.montage:
        break;
    }
    c.restore();
    _lamps(c, s, light);
  }

  static void _lamps(Canvas c, Size s, BritainTimeOfDay light) {
    for (final x in [.045, .49]) {
      final bottom = Offset(s.width * x, s.height * .855),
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
    _train.dispose();
    _car.dispose();
    _boat.dispose();
  }
}
