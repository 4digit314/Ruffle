import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/germany_theme.dart';
import '../application/scene_contract.dart';
import 'host_rig.dart';

const _ink = GermanyColors.ink, _paper = GermanyColors.paper;
const _stone = GermanyColors.stone, _roof = GermanyColors.roof;
const _pine = GermanyColors.pine;
const _red = GermanyColors.red, _gold = GermanyColors.gold;
const _blue = GermanyColors.blue;

/// Seven bounded size/lighting scenery pictures and one original rail cut-out.
/// No retained frame history; shared rig and skin are unchanged.
final class GermanyArtwork {
  GermanyArtwork() {
    _train = _record(_drawTrain);
  }
  final host = HostArtwork(germanyContent[GermanyPreset.berlin]!.skin);
  late final ui.Picture _train;
  final _scenery = <GermanyPreset, ui.Picture>{};
  final _effect = Paint();
  Size? _size;
  GermanyTimeOfDay? _lighting;
  bool _disposed = false;
  int sceneryBuilds = 0;
  int get pictureCount => _scenery.length + (_disposed ? 0 : 1);
  int get approximatePictureBytes => _disposed
      ? 0
      : [
          ..._scenery.values,
          _train,
        ].fold(0, (n, p) => n + p.approximateBytesUsed);
  Future<void> prepare() => host.prepare();
  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  void _prepareSize(Size size, GermanyTimeOfDay lighting) {
    assert(!_disposed);
    if (_size == size && _lighting == lighting) return;
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _size = size;
    _lighting = lighting;
    for (final scene in germanyLeaves) {
      _scenery[scene] = _record((c) => _background(c, size, scene, lighting));
      sceneryBuilds++;
    }
  }

  void paint(
    Canvas c,
    Size size,
    GermanyPreset preset,
    SceneRole role,
    double seconds, {
    double? ambientSeconds,
    GermanyTimeOfDay timeOfDay = GermanyTimeOfDay.daylight,
  }) {
    if (size.isEmpty) return;
    _prepareSize(size, timeOfDay);
    final world = role == SceneRole.poster ? 0.0 : ambientSeconds ?? seconds;
    c.save();
    c.clipRect(Offset.zero & size);
    if (preset == GermanyPreset.montage && role == SceneRole.poster) {
      c.drawColor(const Color(_paper), BlendMode.src);
      final portrait = size.height > size.width, columns = portrait ? 2 : 4;
      final card = Size(
        size.width * (portrait ? .43 : .22),
        size.height * (portrait ? .13 : .25),
      );
      for (var i = 0; i < germanyLeaves.length; i++) {
        c.save();
        c.translate(
          size.width * (.03 + (i % columns) * (portrait ? .50 : .245)),
          size.height * (.04 + (i ~/ columns) * (portrait ? .17 : .31)),
        );
        c.clipRect(Offset.zero & card);
        _background(c, card, germanyLeaves[i], timeOfDay);
        _motion(c, card, germanyLeaves[i], 0);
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
      final story = germanyMoment(preset, world);
      _scene(
        c,
        size,
        story.scene,
        story.seconds,
        passingTrain: preset != GermanyPreset.montage,
      );
      if (story.next != null) {
        c.saveLayer(
          Offset.zero & size,
          _effect..color = Color.fromRGBO(255, 255, 255, story.blend),
        );
        _scene(
          c,
          size,
          story.next!,
          0,
          passingTrain: preset != GermanyPreset.montage,
        );
        c.restore();
      }
    }
    // Montage: one host rides the open observation platform. The carriage is
    // behind him; its low rail is painted afterwards. Cities remain postcards.
    if (preset == GermanyPreset.montage) _tourTrain(c, size, world);
    c.save();
    final shift = germanyHostShift(preset, role, seconds, size);
    c.translate(shift.dx, shift.dy);
    paintHost(
      c,
      size,
      host,
      germanyPose(preset, role, seconds),
      geometry: germanyContent[preset]!.geometry,
    );

    c.restore();
    if (preset == GermanyPreset.montage) {
      _platformRail(c, size);
    }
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

  void _scene(
    Canvas c,
    Size s,
    GermanyPreset scene,
    double seconds, {
    bool passingTrain = true,
  }) {
    c.drawPicture(_scenery[scene]!);
    _motion(c, s, scene, seconds, passingTrain: passingTrain);
  }

  static double _unit(Size s) =>
      math.min(s.shortestSide / 700, s.width * .44 / 500);
  void _tourTrain(Canvas c, Size size, double seconds) {
    c.save();
    final at = germanyPlatformOrigin(size);
    c.translate(at.dx, at.dy);
    c.scale(size.shortestSide / 1050);
    c.drawPicture(_train);
    _wheels(c, seconds);
    c.restore();
  }

  static void _platformRail(Canvas c, Size s) {
    c.save();
    final at = germanyPlatformOrigin(s);
    c.translate(at.dx, at.dy);
    c.scale(s.shortestSide / 1050);
    for (final x in [-40.0, 40.0]) {
      _line(c, Offset(x, -2), Offset(x, -95), _gold, 2);
    }
    _line(c, const Offset(-40, -95), const Offset(40, -95), _gold, 2);
    c.restore();
  }

  void _motion(
    Canvas c,
    Size s,
    GermanyPreset scene,
    double seconds, {
    bool passingTrain = true,
  }) {
    final t = seconds % 60;
    for (var i = 0; i < 3; i++) {
      final p =
          (t / 60 + i / 3 + germanyContent[scene]!.seeds.overlay % 19 / 19) % 1;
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
    if (scene == GermanyPreset.berlin && passingTrain) {
      c.save();
      c.translate(s.width * germanyTrainX(t), s.height * .84);
      c.scale(math.min(s.shortestSide / 1050, s.width * .32 / 390));
      c.drawPicture(_train);
      _wheels(c, t);
      c.restore();
    }
    if ([
      GermanyPreset.cologne,
      GermanyPreset.bonn,
      GermanyPreset.bamberg,
    ].contains(scene)) {
      // Small ripples fade at wrap; no discontinuous water displacement.
      for (var i = 0; i < 12; i++) {
        final p = (t / 60 + i / 12) % 1;
        final x = s.width * (.02 + p * .57),
            y = s.height * (.77 + (i % 3) * .018);
        _line(
          c,
          Offset(x, y),
          Offset(x + s.width * .025, y),
          Color.fromRGBO(235, 225, 199, .3 * math.sin(p * math.pi)).toARGB32(),
          1,
        );
      }
      if (scene != GermanyPreset.bamberg) {
        c.save();
        c.translate(s.width * (-.15 + 1.3 * t / 60), s.height * .795);
        c.scale(math.min(s.shortestSide / 1500, s.width * .09 / 100));
        _shape(
          c,
          _poly(const [
            Offset(-50, 0),
            Offset(50, 0),
            Offset(35, 15),
            Offset(-38, 15),
          ]),
          _paper,
        );
        _box(c, const Rect.fromLTWH(-30, -18, 55, 18), _red);
        for (var i = 0; i < 4; i++) {
          _box(c, Rect.fromLTWH(-26 + i * 13, -14, 8, 7), _blue);
        }
        c.restore();
      }
    }
    if (scene == GermanyPreset.festival) {
      _at(c, s, .33, .81, .72, (c) {
        final dy = math.sin(t * math.pi / 3) * 2;
        _line(c, const Offset(-24, -72), Offset(-33, -56 + dy), 0xffc99e7f, 5);
        _line(c, const Offset(24, -72), Offset(33, -56 - dy), 0xffc99e7f, 5);
      });
    }
  }

  static void _background(
    Canvas c,
    Size s,
    GermanyPreset scene,
    GermanyTimeOfDay lighting,
  ) {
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
    if (lighting == GermanyTimeOfDay.daylight ||
        lighting == GermanyTimeOfDay.sunset) {
      final center = Offset(
        s.width * .66,
        s.height * (lighting == GermanyTimeOfDay.sunset ? .58 : .22),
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
    final grain = Paint()..color = const Color(0x107b715c);
    for (var i = 0; i < 130; i++) {
      final x = ((i * 73) % 137) / 137 * s.width;
      final y = ((i * 29) % 127) / 127 * s.height;
      c.drawLine(Offset(x, y), Offset(x + 6, y - 1), grain);
    }
    c.drawRect(
      Rect.fromLTWH(0, s.height * .73, s.width, s.height * .27),
      Paint()..color = lighting.ground,
    );
    c.drawRect(
      Rect.fromLTWH(0, s.height * .87, s.width, s.height * .13),
      Paint()..color = lighting.paving,
    );
    // Low distant roofline and quiet paving never compete with winner text.
    for (var i = 0; i < 13; i++) {
      final x = s.width * i / 28, h = s.height * (.018 + (i % 3) * .006);
      c.drawRect(
        Rect.fromLTWH(x, s.height * .73 - h, s.width / 30, h),
        Paint()..color = Color.lerp(lighting.ground, lighting.skyTop, .28)!,
      );
    }
    for (var i = 0; i < 6; i++) {
      _line(
        c,
        Offset(0, s.height * (.75 + i * i * .004)),
        Offset(s.width * .58, s.height * (.75 + i * i * .004)),
        0x28706d65,
        .8,
      );
    }
    if ([
      GermanyPreset.cologne,
      GermanyPreset.bonn,
      GermanyPreset.bamberg,
    ].contains(scene)) {
      c.drawRect(
        Rect.fromLTWH(0, s.height * .735, s.width * .66, s.height * .105),
        Paint()
          ..color = Color.lerp(const Color(0xff789fa5), lighting.skyTop, .28)!,
      );
      if (lighting.lampsOn) {
        for (var i = 0; i < 14; i++) {
          final x = s.width * (.055 + i * .037),
              y = s.height * (.755 + (i % 3) * .023);
          _line(
            c,
            Offset(x, y),
            Offset(x + s.width * .016, y),
            0x66eac58b,
            1.3,
          );
        }
      }
    }
    c.saveLayer(
      Offset.zero & s,
      Paint()
        ..colorFilter = ColorFilter.mode(
          lighting.materialTint,
          BlendMode.modulate,
        ),
    );
    c.save();
    c.translate(s.width * .23, s.height * .73);
    c.scale(_unit(s));
    switch (scene) {
      case GermanyPreset.berlin:
        _berlin(c, lighting);
      case GermanyPreset.munich:
        _munich(c, lighting);
      case GermanyPreset.stuttgart:
        _stuttgart(c, lighting);
      case GermanyPreset.cologne:
        _cologne(c, lighting);
      case GermanyPreset.bonn:
        _bonn(c, lighting);
      case GermanyPreset.bamberg:
        _bamberg(c, lighting);
      case GermanyPreset.festival:
        _garden(c, lighting);
      case GermanyPreset.montage:
        throw ArgumentError('montage contains postcards');
    }
    c.restore();
    if (scene == GermanyPreset.festival) {
      _at(c, s, .33, .81, .72, _accordionist);
      _at(c, s, .12, .82, .65, (c) => _person(c, _red));
      _at(c, s, .52, .83, .68, _table);
    }
    if (scene == GermanyPreset.bonn) {
      _at(c, s, .39, .81, .65, _violinist);
      _at(c, s, .54, .82, .62, (c) => _person(c, _blue));
    }
    _at(
      c,
      s,
      .93,
      .804,
      .70,
      (c) => _person(c, scene == GermanyPreset.munich ? _red : _pine),
    );
    c.restore();
    _streetLights(c, s, lighting);
  }

  static void _streetLights(Canvas c, Size s, GermanyTimeOfDay light) {
    for (final x in [.055, .60]) {
      final base = Offset(s.width * x, s.height * .855),
          h = s.shortestSide * .15;
      _line(c, base, base - Offset(0, h), _ink, 1.5);
      final top = base - Offset(0, h);
      _box(
        c,
        Rect.fromCenter(center: top - const Offset(0, 5), width: 8, height: 12),
        light.lampsOn ? 0xffffd590 : 0xffc0b9a2,
        1,
      );
      if (light.lampsOn) {
        c.drawCircle(
          top - const Offset(0, 5),
          s.shortestSide * .055,
          Paint()
            ..shader = ui.Gradient.radial(
              top - const Offset(0, 5),
              s.shortestSide * .055,
              [const Color(0x55ffdb9a), const Color(0x00ffdb9a)],
            ),
        );
        c.drawOval(
          Rect.fromCenter(
            center: base,
            width: s.shortestSide * .11,
            height: s.shortestSide * .014,
          ),
          Paint()..color = const Color(0x20ffd490),
        );
      }
    }
  }

  static void _berlin(Canvas c, GermanyTimeOfDay light) {
    // Two rows of six Doric columns, deep entablature, open five passages.
    _box(c, const Rect.fromLTWH(-244, -22, 488, 22), _stone);
    _box(c, const Rect.fromLTWH(-214, -250, 428, 29), 0xffc6b999);
    _box(c, const Rect.fromLTWH(-226, -264, 452, 14), _stone);
    _box(c, const Rect.fromLTWH(-176, -294, 352, 30), _stone);
    for (var i = 0; i < 24; i++) {
      _line(
        c,
        Offset(-207 + i * 18, -245),
        Offset(-207 + i * 18, -226),
        _roof,
        .8,
      );
    }
    for (var i = 0; i < 6; i++) {
      final x = -177 + i * 71.0;
      _box(c, Rect.fromLTWH(x + 6, -218, 24, 192), 0xffa49f89, 1);
      _shape(
        c,
        _poly([
          Offset(x - 10, -220),
          Offset(x + 12, -220),
          Offset(x + 16, -25),
          Offset(x - 14, -25),
        ]),
        _stone,
        1.2,
      );
      for (var j = 0; j < 4; j++) {
        _line(
          c,
          Offset(x - 6 + j * 5, -208),
          Offset(x - 8 + j * 6, -37),
          0xffa69f87,
          .8,
        );
      }
      _box(c, Rect.fromLTWH(x - 18, -226, 38, 9), _paper, 1);
      _box(c, Rect.fromLTWH(x - 19, -29, 41, 9), _stone, 1);
    }
    for (final side in [-1.0, 1.0]) {
      final x = side * 244;
      _box(c, Rect.fromLTWH(x - 27, -115, 54, 94), _stone);
      _shape(
        c,
        _poly([Offset(x - 33, -115), Offset(x, -139), Offset(x + 33, -115)]),
        _paper,
        1,
      );
      _box(c, Rect.fromLTWH(x - 10, -86, 20, 65), 0xff838b7d, 1);
    }
    // Original compressed quadriga: four horse necks, wheels and winged driver.
    _box(c, const Rect.fromLTWH(-56, -307, 112, 13), 0xff66857c, 1);
    for (var i = 0; i < 4; i++) {
      final x = -40 + i * 26.0;
      _shape(
        c,
        _poly([
          Offset(x - 5, -309),
          Offset(x - 8, -326),
          Offset(x - 3, -344),
          Offset(x + 5, -349),
          Offset(x + 10, -340),
          Offset(x + 2, -334),
          Offset(x + 7, -309),
        ]),
        0xff5d7e75,
        1,
      );
      _line(c, Offset(x - 4, -310), Offset(x - 10, -302), 0xff4d6e65, 2);
    }
    _oval(c, const Rect.fromLTWH(-6, -371, 12, 14), 0xff5d7e75, 1);
    _line(c, const Offset(0, -356), const Offset(0, -324), 0xff5d7e75, 8);
    _line(c, const Offset(-2, -352), const Offset(-27, -364), 0xff5d7e75, 5);
    _line(c, const Offset(2, -352), const Offset(27, -364), 0xff5d7e75, 5);
    _line(c, const Offset(13, -348), const Offset(13, -390), 0xff5d7e75, 2);
    _oval(c, const Rect.fromLTWH(6, -395, 14, 9), _gold, 1);
    for (final x in [-26.0, 26.0]) {
      _oval(c, Rect.fromLTWH(x - 8, -308, 16, 16), 0xff66857c, 1);
    }
    for (var y = -283.0; y < -265; y += 6) {
      _line(c, Offset(-164, y), Offset(164, y), 0xffb0a387, .7);
    }
  }

  static void _munich(Canvas c, GermanyTimeOfDay light) {
    // Neo-Gothic facade, arcaded base, stepped gables and clock/Glockenspiel tower.
    _box(c, const Rect.fromLTWH(-238, -170, 476, 166), 0xffc0b6a4);
    for (var bay = 0; bay < 14; bay++) {
      final x = -225 + bay * 34.0;
      _pointed(c, Rect.fromLTWH(x, -46, 19, 42), 0xff636d68, 1);
      for (var row = 0; row < 3; row++) {
        _pointed(
          c,
          Rect.fromLTWH(x + 2, -150 + row * 34, 14, 23),
          _pane(light, bay + row),
          1,
        );
      }
      _line(c, Offset(x - 5, -168), Offset(x - 5, -6), _stone, 3);
      _line(c, Offset(x - 7, -171), Offset(x - 5, -190), _roof, 2);
    }
    _roofCourses(c, -242, -172, 484, 45);
    for (final x in [-175.0, -105.0, 110.0, 180.0]) {
      _shape(
        c,
        _poly([Offset(x - 22, -172), Offset(x, -216), Offset(x + 22, -172)]),
        _stone,
        1,
      );
      _pointed(c, Rect.fromLTWH(x - 7, -196, 14, 21), _blue, 1);
      _line(c, Offset(x, -215), Offset(x, -226), _ink, 1);
    }
    _box(c, const Rect.fromLTWH(-35, -330, 70, 327), _stone);
    for (final x in [-38.0, 31.0]) {
      _box(c, Rect.fromLTWH(x, -337, 7, 312), 0xffa89f89, 1);
      _spire(c, x + 3, -337, 10, 42);
    }
    _box(c, const Rect.fromLTWH(-40, -325, 80, 10), _paper, 1);
    _clock(c, const Offset(0, -288), 22);
    _pointed(c, const Rect.fromLTWH(-20, -240, 40, 67), 0xff709188, 1);
    for (var row = 0; row < 2; row++) {
      for (var i = 0; i < 4; i++) {
        final x = -14 + i * 9.0, y = -218 + row * 25.0;
        _oval(c, Rect.fromLTWH(x - 2, y - 8, 4, 5), _gold, .5);
        _line(
          c,
          Offset(x, y - 3),
          Offset(x, y + 5),
          i.isEven ? _red : _blue,
          3,
        );
      }
      _line(
        c,
        Offset(-22, -207 + row * 25),
        Offset(22, -207 + row * 25),
        _gold,
        1,
      );
    }
    _spire(c, 0, -332, 36, 90);
    _pointed(c, const Rect.fromLTWH(-13, -146, 26, 42), _pane(light, 1));
    _pointed(c, const Rect.fromLTWH(-15, -64, 30, 61), 0xff636d68);
    _box(c, const Rect.fromLTWH(-250, 0, 500, 12), _stone);
    for (final x in [-209.0, -141.0, -73.0, 73.0, 141.0, 209.0]) {
      _shape(
        c,
        _poly([Offset(x - 8, -117), Offset(x, -131), Offset(x + 8, -117)]),
        _paper,
        .8,
      );
      _box(c, Rect.fromLTWH(x - 9, -114, 18, 3), _stone, .7);
      _line(c, Offset(x - 12, -167), Offset(x - 12, -54), 0xffa79f8b, .8);
    }
    for (var i = 0; i < 23; i++) {
      final x = -230 + i * 20.0;
      _pointedOutline(c, Rect.fromLTWH(x, -166, 12, 13), _stone, .8);
    }
    // Marian column stays left of the central shared text reservation.
    _box(c, const Rect.fromLTWH(-189, -40, 42, 12), _stone);
    _line(c, const Offset(-168, -42), const Offset(-168, -150), _stone, 9);
    _oval(c, const Rect.fromLTWH(-173, -174, 10, 13), _gold, 1);
    _shape(
      c,
      _poly(const [Offset(-168, -163), Offset(-180, -144), Offset(-156, -144)]),
      _gold,
      1,
    );
  }

  static void _stuttgart(Canvas c, GermanyTimeOfDay light) {
    // Three-wing palace, mansard roofs, central pediment and Jubilee Column.
    _palaceWing(c, -240, -118, 480, 118, light);
    _palaceWing(c, -244, -160, 102, 160, light);
    _palaceWing(c, 142, -160, 102, 160, light);
    _shape(
      c,
      _poly(const [Offset(-68, -118), Offset(0, -162), Offset(68, -118)]),
      _paper,
      1,
    );
    for (var i = 0; i < 5; i++) {
      _line(
        c,
        Offset(-42 + i * 21, -110),
        Offset(-42 + i * 21, -10),
        _stone,
        5,
      );
    }
    _box(c, const Rect.fromLTWH(-22, -100, 44, 55), _pane(light, 1));
    _box(c, const Rect.fromLTWH(-38, 21, 76, 15), _stone);
    _box(c, const Rect.fromLTWH(-26, -13, 52, 36), _stone);
    _line(c, const Offset(0, -14), const Offset(0, -246), _stone, 14);
    for (var i = 0; i < 20; i++) {
      _line(
        c,
        Offset(-6, -28 - i * 10),
        Offset(6, -28 - i * 10),
        0xffa69b83,
        .7,
      );
    }
    _box(c, const Rect.fromLTWH(-15, -255, 30, 10), _gold, 1);
    _oval(c, const Rect.fromLTWH(-7, -285, 14, 13), 0xff66857c, 1);
    _shape(
      c,
      _poly(const [Offset(0, -274), Offset(-13, -250), Offset(13, -250)]),
      0xff66857c,
      1,
    );
    _line(c, const Offset(-5, -271), const Offset(-26, -282), 0xff66857c, 4);
    _line(c, const Offset(5, -271), const Offset(26, -282), 0xff66857c, 4);
    for (final x in [-147.0, 147.0]) {
      _oval(c, Rect.fromLTWH(x - 53, 25, 106, 22), _stone, 1);
      _oval(c, Rect.fromLTWH(x - 44, 27, 88, 14), 0xff80a2a3, 1);
      _line(c, Offset(x, 26), Offset(x, -3), _stone, 5);
      for (var j = -2; j <= 2; j++) {
        c.drawPath(
          Path()
            ..moveTo(x, 4)
            ..quadraticBezierTo(x + j * 12, -20, x + j * 19, 28),
          Paint()
            ..color = const Color(0xffb7d1ce)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  static void _cologne(Canvas c, GermanyTimeOfDay light) {
    // Tall openwork twin spires, belfries, buttresses, tracery and three portals.
    _box(c, const Rect.fromLTWH(-119, -220, 238, 216), 0xffa99f89);
    _shape(
      c,
      _poly(const [Offset(-62, -220), Offset(0, -291), Offset(62, -220)]),
      _stone,
    );
    for (final x in [-96.0, 96.0]) {
      _box(c, Rect.fromLTWH(x - 33, -301, 66, 300), _stone);
      for (var row = 0; row < 3; row++) {
        _pointed(
          c,
          Rect.fromLTWH(x - 21, -287 + row * 71, 42, 56),
          _pane(light, row + 1),
          1,
        );
        _line(
          c,
          Offset(x, -270 + row * 71),
          Offset(x, -231 + row * 71),
          _stone,
          2,
        );
        _box(c, Rect.fromLTWH(x - 36, -231 + row * 71, 72, 5), 0xffbfb39a, 1);
      }
      _spire(c, x, -302, 35, 162);
      for (var j = 0; j < 7; j++) {
        final y = -320 - j * 19.0, half = 29 * (1 - j / 8);
        _shape(
          c,
          _poly([
            Offset(x - half, y),
            Offset(x, y - 17),
            Offset(x + half, y),
            Offset(x, y + 9),
          ]),
          0xff92a196,
          .7,
        );
        _line(c, Offset(x, y + 8), Offset(x, y - 18), _stone, 1.2);
        for (final sign in [-1.0, 1.0]) {
          _line(
            c,
            Offset(x + sign * (half + 1), y),
            Offset(x + sign * (half + 6), y - 6),
            _stone,
            1.2,
          );
        }
      }
      for (var row = 0; row < 3; row++) {
        for (var j = 0; j < 3; j++) {
          _pointedOutline(
            c,
            Rect.fromLTWH(x - 16 + j * 11, -278 + row * 71, 10, 45),
            _stone,
            1,
          );
        }
      }

      for (var j = 0; j < 9; j++) {
        final y = -316 - j * 15.0, half = 30 * (1 - j / 10);
        _line(c, Offset(x - half, y), Offset(x + half, y), _stone, 1);
        _line(
          c,
          Offset(x - half, y),
          Offset(x + half * .7, y - 14),
          0xff7c8175,
          .7,
        );
        _line(
          c,
          Offset(x + half, y),
          Offset(x - half * .7, y - 14),
          0xff7c8175,
          .7,
        );
      }
      for (final sign in [-1.0, 1.0]) {
        _line(
          c,
          Offset(x + sign * 31, -2),
          Offset(x + sign * 31, -308),
          0xff8e8d7c,
          5,
        );
        _spire(c, x + sign * 31, -304, 8, 38);
      }
    }
    _pointed(c, const Rect.fromLTWH(-37, -224, 74, 105), _pane(light, 1), 2);
    for (var i = 0; i < 5; i++) {
      final x = -28 + i * 14.0;
      _pointedOutline(c, Rect.fromLTWH(x - 5, -192, 10, 69), _stone, 1.3);
    }
    for (final x in [-15.0, 15.0]) {
      _oval(c, Rect.fromCircle(center: Offset(x, -192), radius: 12), _stone, 1);
      _pointed(c, Rect.fromLTWH(x - 6, -211, 12, 23), _blue, .7);
    }
    _pointedOutline(c, const Rect.fromLTWH(-43, -232, 86, 115), _stone, 2);
    for (var row = 0; row < 8; row++) {
      for (var i = 0; i < 4; i++) {
        final x = -60 + i * 37.0 + (row.isOdd ? 9 : 0), y = -214 + row * 24.0;
        if (x.abs() > 45) {
          _line(c, Offset(x, y), Offset(x + 16, y), 0xff8e8d7c, .6);
        }
      }
    }
    for (final x in [-83.0, 0.0, 83.0]) {
      _pointed(c, Rect.fromLTWH(x - 23, -91, 46, 87), 0xff5c6664, 1);
      _pointedOutline(c, Rect.fromLTWH(x - 30, -103, 60, 101), _stone, 3);
      _pointedOutline(c, Rect.fromLTWH(x - 35, -112, 70, 110), 0xff8f8e7d, 1);
    }
    for (final sign in [-1.0, 1.0]) {
      for (var j = 0; j < 3; j++) {
        final x = sign * (138 + j * 30.0);
        _box(
          c,
          Rect.fromLTWH(x - 8, -112 + j * 17, 16, 114 - j * 17),
          _stone,
          1,
        );
        _spire(c, x, -110 + j * 17, 9, 38);
        _line(
          c,
          Offset(sign * 119, -164 + j * 24),
          Offset(x, -77 + j * 15),
          _stone,
          8,
        );
      }
    }
    _box(c, const Rect.fromLTWH(-228, 0, 456, 14), _stone);
    // A separate low Rhine bridge; no distant city in the same skyline.
    for (var i = 0; i < 5; i++) {
      final x = -230 + i * 100.0;
      _line(c, Offset(x, 50), Offset(x + 90, 50), _ink, 4);
      c.drawPath(
        Path()
          ..moveTo(x, 50)
          ..quadraticBezierTo(x + 45, 12, x + 90, 50),
        Paint()
          ..color = const Color(_pine)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  static void _bonn(Canvas c, GermanyTimeOfDay light) {
    // Interpretive Alter Zoll cultural terrace, Rhine, chestnuts and pavilion.
    _shape(
      c,
      _poly(const [
        Offset(-235, 8),
        Offset(230, 8),
        Offset(180, 46),
        Offset(-205, 46),
      ]),
      _stone,
    );
    for (var row = 0; row < 4; row++) {
      for (var i = 0; i < 16; i++) {
        final x = -219 + i * 27.0 + (row.isOdd ? 13 : 0), y = 14 + row * 8.0;
        _line(c, Offset(x, y), Offset(x + 23, y), 0xff958b75, .7);
      }
    }
    _tree(c, -178, -9, .85);
    _tree(c, 183, -15, .72);
    _box(c, const Rect.fromLTWH(-97, -18, 194, 16), _stone);
    for (final x in [-80.0, -30.0, 30.0, 80.0]) {
      _line(c, Offset(x, -18), Offset(x, -149), _pine, 5);
    }
    _shape(
      c,
      _poly(const [Offset(-113, -147), Offset(0, -203), Offset(113, -147)]),
      _roof,
    );
    for (var i = 0; i < 10; i++) {
      _line(
        c,
        Offset(-101 + i * 22, -148),
        const Offset(0, -199),
        0xffc6b69b,
        .7,
      );
    }
    _line(c, const Offset(0, -205), const Offset(0, -221), _gold, 2);
    _line(c, const Offset(-92, -48), const Offset(92, -48), _pine, 3);
    for (var i = 0; i < 13; i++) {
      _line(c, Offset(-90 + i * 15, -48), Offset(-90 + i * 15, -20), _pine, 1);
    }
    _box(c, const Rect.fromLTWH(-12, -91, 28, 21), _paper, 1);
    _line(c, const Offset(2, -70), const Offset(2, -23), _ink, 2);
    for (var j = 0; j < 5; j++) {
      _line(c, Offset(-10, -87 + j * 3), Offset(12, -87 + j * 3), _ink, .4);
    }
    for (final x in [-141.0, 130.0]) {
      _box(c, Rect.fromLTWH(x, -46, 66, 8), _roof, 1);
      _line(c, Offset(x + 8, -38), Offset(x + 8, -10), _ink, 3);
      _line(c, Offset(x + 58, -38), Offset(x + 58, -10), _ink, 3);
    }
  }

  static void _bamberg(Canvas c, GermanyTimeOfDay light) {
    // Island town hall: painted main block, bridge tower and timbered overhang.
    _shape(
      c,
      _poly(const [
        Offset(-238, 30),
        Offset(229, 30),
        Offset(198, 53),
        Offset(-211, 53),
      ]),
      _stone,
    );
    _box(c, const Rect.fromLTWH(-176, -203, 266, 218), 0xffd5bd8e);
    _roofCourses(c, -187, -203, 288, 65);
    for (var row = 0; row < 3; row++) {
      for (var i = 0; i < 6; i++) {
        final x = -160 + i * 40.0, y = -174 + row * 54.0;
        _box(c, Rect.fromLTWH(x, y, 18, 31), _pane(light, i + row), 1);
        _line(c, Offset(x - 3, y - 3), Offset(x + 21, y - 3), _stone, 2);
        _line(c, Offset(x - 3, y + 33), Offset(x + 21, y + 33), _stone, 2);
        // Abstract warm painted panels, not copied facade frescoes.
        _oval(c, Rect.fromLTWH(x + 23, y + 4, 10, 19), 0xffbb8b6a, .5);
        _line(c, Offset(x + 22, y + 26), Offset(x + 33, y + 26), _gold, 1);
      }
    }
    for (var i = 0; i < 5; i++) {
      final x = -160 + i * 49.0;
      _shape(
        c,
        _poly([Offset(x - 10, -225), Offset(x, -244), Offset(x + 10, -225)]),
        _stone,
        1,
      );
      _box(c, Rect.fromLTWH(x - 7, -225, 14, 15), _pane(light, i), .8);
    }
    for (var row = 0; row < 3; row++) {
      for (var i = 0; i < 6; i++) {
        final x = -160 + i * 40.0, y = -174 + row * 54.0;
        _line(c, Offset(x + 9, y + 1), Offset(x + 9, y + 30), _stone, .8);
        _line(c, Offset(x + 1, y + 13), Offset(x + 17, y + 13), _stone, .7);
        for (final dx in [-6.0, 23.0]) {
          _line(c, Offset(x + dx, y + 4), Offset(x + dx, y + 28), _pine, 3);
        }
        _shape(
          c,
          _poly([
            Offset(x + 26, y - 3),
            Offset(x + 32, y + 4),
            Offset(x + 26, y + 11),
            Offset(x + 20, y + 4),
          ]),
          0xffe6c594,
          .6,
        );
        _line(
          c,
          Offset(x + 22, y + 35),
          Offset(x + 34, y + 35),
          0xffa87d5c,
          1.2,
        );
      }
    }
    _box(c, const Rect.fromLTWH(84, -241, 75, 260), _stone);
    _pointed(c, const Rect.fromLTWH(96, -49, 51, 69), 0xff5e6a63, 1);
    _clock(c, const Offset(121, -195), 18);
    _box(c, const Rect.fromLTWH(99, -154, 44, 45), _pane(light, 1), 1);
    _box(c, const Rect.fromLTWH(79, -245, 85, 11), _paper, 1);
    _shape(
      c,
      Path()
        ..moveTo(79, -246)
        ..cubicTo(95, -265, 91, -279, 105, -290)
        ..lineTo(137, -290)
        ..cubicTo(151, -279, 146, -265, 164, -246)
        ..close(),
      _roof,
      1,
    );
    _box(c, const Rect.fromLTWH(107, -313, 28, 25), _stone, 1);
    _shape(
      c,
      Path()
        ..moveTo(103, -313)
        ..quadraticBezierTo(122, -348, 139, -313)
        ..close(),
      _roof,
      1,
    );
    _line(c, const Offset(121, -338), const Offset(121, -356), _gold, 2);
    // Timbered Rottmeisterhaus projects toward the river.
    _box(c, const Rect.fromLTWH(-181, -22, 144, 106), _paper);
    _shape(
      c,
      _poly(const [Offset(-194, -22), Offset(-109, -97), Offset(-23, -22)]),
      _roof,
    );
    for (final x in [-174.0, -112.0, -45.0]) {
      _line(c, Offset(x, -18), Offset(x, 83), _roof, 6);
    }
    for (final y in [13.0, 49.0, 82.0]) {
      _line(c, Offset(-181, y), Offset(-37, y), _roof, 5);
    }
    for (var i = 0; i < 2; i++) {
      final x = -173 + i * 66.0;
      _line(c, Offset(x, 16), Offset(x + 57, 47), _roof, 4);
      _line(c, Offset(x + 57, 16), Offset(x, 47), _roof, 4);
      _box(c, Rect.fromLTWH(x + 16, -12, 25, 23), _pane(light, i), 1);
      _box(c, Rect.fromLTWH(x + 16, 54, 25, 22), _pane(light, i + 1), 1);
    }
    // Two stone bridge spans read clearly against the water.
    for (final x in [-257.0, 175.0]) {
      _line(c, Offset(x, 15), Offset(x + 80, 15), _stone, 17);
      c.drawPath(
        Path()
          ..moveTo(x, 48)
          ..quadraticBezierTo(x + 40, -6, x + 80, 48),
        Paint()
          ..color = const Color(_stone)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12,
      );
      for (var i = 0; i < 5; i++) {
        _line(c, Offset(x + i * 18, -3), Offset(x + i * 18, 10), _stone, 3);
      }
    }
  }

  static void _garden(Canvas c, GermanyTimeOfDay light) {
    _tree(c, -180, 10, 1.0);
    _tree(c, 170, 7, .93);
    _box(c, const Rect.fromLTWH(-126, -111, 252, 116), 0xffdfd1af);
    _roofCourses(c, -140, -111, 280, 58);
    for (var i = 0; i < 5; i++) {
      _box(c, Rect.fromLTWH(-110 + i * 48, -86, 26, 37), _pane(light, i), 1);
    }
    _line(c, const Offset(-233, -174), const Offset(238, -174), _ink, 1);
    for (var i = 0; i < 13; i++) {
      final x = -224 + i * 36.0;
      _shape(
        c,
        _poly([Offset(x, -174), Offset(x + 20, -174), Offset(x + 10, -153)]),
        i.isEven ? _blue : _paper,
        .7,
      );
      if (light.lampsOn) {
        _oval(c, Rect.fromLTWH(x + 6, -178, 6, 6), 0xffffd590, .5);
      }
    }
    for (final x in [-117.0, 97.0]) {
      _atLocal(c, Offset(x, 22), .7, _table);
    }
    _atLocal(c, const Offset(-87, 6), .54, (c) => _person(c, _blue));
    _atLocal(c, const Offset(128, 5), .54, (c) => _person(c, _red));
  }

  static void _tree(Canvas c, double x, double y, double scale) {
    _atLocal(c, Offset(x, y), scale, (c) {
      _line(c, Offset.zero, const Offset(0, -185), 0xff827357, 14);
      for (var i = 0; i < 5; i++) {
        final a = -math.pi + .35 + i * .55,
            at = Offset(math.cos(a) * 69, -192 + math.sin(a) * 46);
        _line(c, const Offset(0, -115), at, 0xff827357, 5);
        _oval(
          c,
          Rect.fromCenter(center: at, width: 110, height: 93),
          i.isEven ? _pine : 0xff87976f,
          1,
        );
        for (var j = 0; j < 8; j++) {
          final p = at + Offset(-38 + (j % 4) * 23, -24 + (j ~/ 4) * 36);
          _line(c, p, p + const Offset(10, -6), 0xffabb38b, .8);
          _line(c, p, p + const Offset(-5, -11), 0xffabb38b, .8);
        }
      }
    });
  }

  static void _palaceWing(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    GermanyTimeOfDay light,
  ) {
    _box(c, Rect.fromLTWH(x, y, w, h), _stone);
    _roofCourses(c, x - 7, y, w + 14, 38);
    final bays = (w / 28).floor();
    for (var i = 0; i < bays; i++) {
      for (var row = 0; row < 2; row++) {
        final wx = x + 9 + i * (w - 10) / bays, wy = y + 18 + row * (h * .40);
        _box(c, Rect.fromLTWH(wx, wy, 13, h * .24), _pane(light, i + row), .8);
        _line(c, Offset(wx - 2, wy - 3), Offset(wx + 15, wy - 3), _paper, 2);
        _line(c, Offset(wx + 6, wy), Offset(wx + 6, wy + h * .24), _stone, .8);
      }
    }
    for (var j = 0; j < 3; j++) {
      _line(
        c,
        Offset(x, y + 9 + j * (h - 13) / 2),
        Offset(x + w, y + 9 + j * (h - 13) / 2),
        0xffb2a58a,
        1,
      );
    }
  }

  static void _roofCourses(Canvas c, double x, double y, double w, double h) {
    _shape(
      c,
      _poly([
        Offset(x, y),
        Offset(x + 17, y - h),
        Offset(x + w - 17, y - h),
        Offset(x + w, y),
      ]),
      _roof,
      1,
    );
    for (var row = 1; row < 6; row++) {
      final yy = y - h + row * h / 6, inset = 17 * (1 - row / 6);
      _line(
        c,
        Offset(x + inset, yy),
        Offset(x + w - inset, yy),
        0xff827568,
        .7,
      );
      for (var i = 0; i < (w / 25).floor(); i++) {
        final xx = x + 20 + i * 25 + (row.isOdd ? 9 : 0);
        if (xx < x + w - 15) {
          _line(c, Offset(xx, yy), Offset(xx - 2, yy + h / 6), 0xffc1a68b, .6);
        }
      }
    }
    for (var i = 0; i < (w / 90).floor(); i++) {
      final xx = x + 40 + i * 90.0;
      _box(c, Rect.fromLTWH(xx, y - h - 15, 9, 18), _stone, 1);
    }
  }

  static int _pane(GermanyTimeOfDay light, int i) =>
      light.lampsOn && i % 3 != 0 ? 0xffedc382 : _blue;
  static void _clock(Canvas c, Offset at, double r) {
    _oval(c, Rect.fromCircle(center: at, radius: r), _paper, 1);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      _line(
        c,
        at + Offset(math.sin(a), math.cos(a)) * r * .83,
        at + Offset(math.sin(a), math.cos(a)) * r * .94,
        _ink,
        1,
      );
    }
    _line(c, at, at + Offset(-r * .4, -r * .25), _ink, 2);
    _line(c, at, at + Offset(r * .18, -r * .65), _ink, 1.4);
  }

  static void _spire(Canvas c, double x, double y, double w, double h) {
    _shape(
      c,
      _poly([Offset(x - w, y), Offset(x, y - h), Offset(x + w, y)]),
      0xff71847c,
      1,
    );
    _line(c, Offset(x, y - h), Offset(x, y - h - 12), _ink, 1);
    _line(c, Offset(x - 5, y - h - 7), Offset(x + 5, y - h - 7), _ink, 1);
  }

  static Path _arch(Rect r) => Path()
    ..moveTo(r.left, r.bottom)
    ..lineTo(r.left, r.top + r.height * .30)
    ..quadraticBezierTo(
      r.left + r.width * .16,
      r.top + r.height * .05,
      r.center.dx,
      r.top,
    )
    ..quadraticBezierTo(
      r.right - r.width * .16,
      r.top + r.height * .05,
      r.right,
      r.top + r.height * .30,
    )
    ..lineTo(r.right, r.bottom)
    ..close();
  static void _pointed(Canvas c, Rect r, int fill, [double width = 1]) {
    _shape(c, _arch(r), fill, width);
    if (r.height > 18 &&
        fill != 0xff5c6664 &&
        fill != 0xff636d68 &&
        fill != 0xff5e6a63) {
      _line(
        c,
        Offset(r.center.dx, r.top + r.height * .22),
        Offset(r.center.dx, r.bottom - 1),
        _stone,
        .8,
      );
      _line(
        c,
        Offset(r.left + 1, r.top + r.height * .66),
        Offset(r.right - 1, r.top + r.height * .66),
        _stone,
        .7,
      );
      c.drawCircle(
        Offset(r.center.dx, r.top + r.height * .23),
        r.width * .15,
        Paint()
          ..color = const Color(_stone)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .7,
      );
    }
  }

  static void _pointedOutline(Canvas c, Rect r, int color, double width) =>
      c.drawPath(
        _arch(r),
        Paint()
          ..color = Color(color)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );

  static void _drawTrain(Canvas c) {
    // Unbranded original observation carriage; open end platform fits rig-v1.
    _box(c, const Rect.fromLTWH(-325, -234, 265, 220), 0xff55766d);
    _shape(
      c,
      _poly(const [
        Offset(-334, -234),
        Offset(-323, -245),
        Offset(-67, -245),
        Offset(-53, -234),
      ]),
      _roof,
      1,
    );
    for (var i = 0; i < 6; i++) {
      _box(c, Rect.fromLTWH(-311 + i * 40, -214, 28, 106), 0xffd9d7b4, 1);
      _line(
        c,
        Offset(-297 + i * 40, -213),
        Offset(-297 + i * 40, -109),
        _ink,
        1,
      );
      _line(
        c,
        Offset(-312 + i * 40, -90),
        Offset(-280 + i * 40, -90),
        _gold,
        1,
      );
    }
    _box(c, const Rect.fromLTWH(-332, -14, 382, 12), _roof, 1);
    _line(c, const Offset(-332, -28), const Offset(-61, -28), _gold, 2);
    for (final x in [-279.0, -109.0, 14.0]) {
      _oval(c, Rect.fromLTWH(x - 14, -1, 28, 28), _ink, 1);
      _oval(c, Rect.fromLTWH(x - 10, 3, 20, 20), 0xffa8a58d, 1);
    }
    _line(c, const Offset(-47, -3), const Offset(-47, -249), _ink, 3);
    _line(c, const Offset(47, -3), const Offset(47, -249), _ink, 3);
    _shape(
      c,
      _poly(const [
        Offset(-57, -249),
        Offset(-44, -260),
        Offset(44, -260),
        Offset(57, -249),
      ]),
      _roof,
      1,
    );
    _line(c, const Offset(-325, 25), const Offset(50, 25), _ink, 2);
  }

  static void _wheels(Canvas c, double t) {
    for (final x in [-279.0, -109.0, 14.0]) {
      for (var j = 0; j < 4; j++) {
        final a = t * math.pi / 3 + j * math.pi / 2;
        _line(
          c,
          Offset(x, 13),
          Offset(x + 9 * math.cos(a), 13 + 9 * math.sin(a)),
          _ink,
          1,
        );
      }
    }
  }

  static void _table(Canvas c) {
    _box(c, const Rect.fromLTWH(-73, -48, 147, 10), _roof, 1);
    for (final x in [-62.0, 59.0]) {
      _line(c, Offset(x, -38), Offset(x, 35), _roof, 6);
    }
    _oval(c, const Rect.fromLTWH(-55, -64, 40, 15), _gold, 1);
    // Pretzel loops and unbranded amber mugs; no drinking animation/audio.
    for (final x in [-43.0, -30.0]) {
      _oval(
        c,
        Rect.fromCenter(center: Offset(x, -62), width: 18, height: 13),
        _gold,
        1,
      );
      _oval(
        c,
        Rect.fromCenter(center: Offset(x, -62), width: 8, height: 5),
        _roof,
        .6,
      );
    }
    for (final x in [9.0, 40.0]) {
      _oval(c, Rect.fromLTWH(x + 10, -66, 13, 16), _paper, 1);
      _box(c, Rect.fromLTWH(x, -70, 15, 23), 0xffcda55d, 1);
      _oval(c, Rect.fromLTWH(x - 1, -73, 17, 7), _paper, .5);
      _line(c, Offset(x + 4, -66), Offset(x + 4, -51), 0xffead3a0, 1);
    }
  }

  static void _accordionist(Canvas c) {
    _person(c, _pine);
    // Waistcoat and modest felt hat belong only to this Bavarian gathering.
    _shape(
      c,
      _poly(const [
        Offset(-20, -87),
        Offset(-4, -82),
        Offset(-4, -35),
        Offset(-22, -29),
      ]),
      0xff90745c,
      1,
    );
    _shape(
      c,
      _poly(const [
        Offset(20, -87),
        Offset(4, -82),
        Offset(4, -35),
        Offset(22, -29),
      ]),
      0xff90745c,
      1,
    );
    _box(c, const Rect.fromLTWH(-16, -139, 32, 14), _pine, 1);
    _line(c, const Offset(-24, -125), const Offset(24, -125), _pine, 4);
    _box(c, const Rect.fromLTWH(-33, -73, 66, 38), _red, 1);
    for (var i = 0; i < 9; i++) {
      _line(c, Offset(-20 + i * 5, -70), Offset(-20 + i * 5, -38), _paper, 1);
    }
    _box(c, const Rect.fromLTWH(-32, -70, 11, 32), _paper, 1);
    for (var i = 0; i < 6; i++) {
      _line(c, Offset(-31, -67 + i * 5), Offset(-22, -67 + i * 5), _ink, .6);
    }
  }

  static void _violinist(Canvas c) {
    _person(c, _blue);
    _oval(c, const Rect.fromLTWH(2, -94, 22, 32), 0xffbd8654, 1);
    _line(c, const Offset(12, -89), const Offset(25, -107), _roof, 5);
    _line(c, const Offset(-16, -77), const Offset(16, -84), 0xffc99e7f, 5);
    _line(c, const Offset(25, -77), const Offset(35, -102), 0xffc99e7f, 5);
    _line(c, const Offset(-4, -108), const Offset(30, -58), _ink, 1);
  }

  static void _person(Canvas c, int coat) {
    _box(c, const Rect.fromLTWH(-16, -32, 10, 76), _ink, 1);
    _box(c, const Rect.fromLTWH(6, -32, 10, 76), _ink, 1);
    _shape(
      c,
      _poly(const [
        Offset(-23, -87),
        Offset(23, -87),
        Offset(28, -29),
        Offset(-28, -29),
      ]),
      coat,
      1,
    );
    _oval(c, const Rect.fromLTWH(-17, -124, 34, 36), 0xffd1a684, 1);
    c.drawCircle(const Offset(7, -109), 2, Paint()..color = const Color(_ink));
    _line(c, const Offset(-17, -123), const Offset(17, -123), _roof, 6);
    _line(c, const Offset(-20, -76), const Offset(-27, -41), coat, 8);
    _line(c, const Offset(20, -76), const Offset(27, -41), coat, 8);
  }

  static void _at(
    Canvas c,
    Size s,
    double x,
    double y,
    double scale,
    void Function(Canvas) draw,
  ) {
    _atLocal(
      c,
      Offset(s.width * x, s.height * y),
      s.shortestSide / 700 * scale,
      draw,
    );
  }

  static void _atLocal(
    Canvas c,
    Offset at,
    double scale,
    void Function(Canvas) draw,
  ) {
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(scale);
    draw(c);
    c.restore();
  }

  static Path _poly(List<Offset> points) => Path()..addPolygon(points, true);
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
  }

  static void _box(Canvas c, Rect r, int fill, [double width = 2]) =>
      _shape(c, Path()..addRect(r), fill, width);
  static void _oval(Canvas c, Rect r, int fill, [double width = 2]) =>
      _shape(c, Path()..addOval(r), fill, width);
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    host.dispose();
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _train.dispose();
  }
}
