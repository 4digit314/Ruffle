import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/estonia_theme.dart';
import '../application/scene_contract.dart';
import 'host_rig.dart';

const _ink = EstoniaColors.ink, _paper = EstoniaColors.paper;
const _stone = EstoniaColors.stone, _roof = EstoniaColors.roof;
const _sea = EstoniaColors.sea, _pine = EstoniaColors.pine;
const _red = EstoniaColors.red, _gold = EstoniaColors.gold;
const _silver = EstoniaColors.silver;

/// Separate regional artwork, with seven size-bound scenery pictures and two
/// reusable ferry/rotor cut-outs. No cached frame history or growing size cache.
final class EstoniaArtwork {
  EstoniaArtwork() {
    _ferry = _record(_drawFerry);
    _rotor = _record(_drawRotor);
  }
  final host = HostArtwork(estoniaContent[EstoniaPreset.oldTown]!.skin);
  late final ui.Picture _ferry, _rotor;
  final _scenery = <EstoniaPreset, ui.Picture>{};
  final _effect = Paint();
  Size? _size;
  EstoniaTimeOfDay? _lighting;
  bool _disposed = false;
  int sceneryBuilds = 0;
  int get pictureCount => _scenery.length + (_disposed ? 0 : 2);
  int get approximatePictureBytes => _disposed
      ? 0
      : [
          ..._scenery.values,
          _ferry,
          _rotor,
        ].fold(0, (n, p) => n + p.approximateBytesUsed);
  Future<void> prepare() => host.prepare();
  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  void _prepareSize(Size size, EstoniaTimeOfDay lighting) {
    assert(!_disposed);
    if (_size == size && _lighting == lighting) return;
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _size = size;
    _lighting = lighting;
    for (final scene in estoniaLeaves) {
      _scenery[scene] = _record((c) => _background(c, size, scene, lighting));
      sceneryBuilds++;
    }
  }

  void paint(
    Canvas c,
    Size size,
    EstoniaPreset preset,
    SceneRole role,
    double seconds, {
    double? ambientSeconds,
    EstoniaTimeOfDay timeOfDay = EstoniaTimeOfDay.daylight,
  }) {
    if (size.isEmpty) return;
    _prepareSize(size, timeOfDay);
    final world = role == SceneRole.poster ? 0.0 : ambientSeconds ?? seconds;
    c.save();
    c.clipRect(Offset.zero & size);
    if (preset == EstoniaPreset.montage && role == SceneRole.poster) {
      c.drawColor(const Color(_paper), BlendMode.src);
      final portrait = size.height > size.width, columns = portrait ? 2 : 4;
      final card = Size(
        size.width * (portrait ? .43 : .22),
        size.height * (portrait ? .13 : .25),
      );
      for (var i = 0; i < estoniaLeaves.length; i++) {
        c.save();
        c.translate(
          size.width * (.03 + (i % columns) * (portrait ? .50 : .245)),
          size.height * (.04 + (i ~/ columns) * (portrait ? .17 : .31)),
        );
        c.clipRect(Offset.zero & card);
        _background(c, card, estoniaLeaves[i], timeOfDay);
        _motion(c, card, estoniaLeaves[i], 0);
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
      final story = estoniaMoment(preset, world);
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
    final shift = estoniaHostShift(preset, role, seconds, size);
    c.translate(shift.dx, shift.dy);
    paintHost(
      c,
      size,
      host,
      estoniaPose(preset, role, seconds),
      geometry: estoniaContent[preset]!.geometry,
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

  void _scene(Canvas c, Size s, EstoniaPreset scene, double seconds) {
    c.drawPicture(_scenery[scene]!);
    _motion(c, s, scene, seconds);
  }

  static double _unit(Size s) =>
      math.min(s.shortestSide / 700, s.width * .44 / 500);
  void _motion(Canvas c, Size s, EstoniaPreset scene, double seconds) {
    final t = seconds % 60;
    for (var i = 0; i < 3; i++) {
      final p =
          (t / 60 + i / 3 + estoniaContent[scene]!.seeds.overlay % 19 / 19) % 1;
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
    if (scene == EstoniaPreset.saaremaa) {
      c.save();
      c.translate(s.width * .23, s.height * .73);
      c.scale(_unit(s));
      c.translate(-25, -174);
      c.rotate(t * math.pi * 4 / 60);
      c.drawPicture(_rotor);
      c.restore();
      final x = estoniaFerryX(t);
      if (x != null) {
        c.save();
        c.translate(s.width * x, s.height * .82);
        c.scale(math.min(s.shortestSide / 1050, s.width * .24 / 300));
        c.drawPicture(_ferry);
        c.restore();
      }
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
    if (scene == EstoniaPreset.kihnu) {
      // A restrained craft-hand motion, not borrowed Seto singing choreography.
      _at(c, s, .93, .78, .82, (c) {
        final dy = math.sin(t * math.pi / 3) * 2;
        _line(c, const Offset(-15, -60), Offset(13, -49 + dy), 0xffc89d7c, 5);
        _line(c, const Offset(17, -58), Offset(-5, -44 - dy), 0xffc89d7c, 5);
      });
    }
    if (scene == EstoniaPreset.setomaa) {
      // Schematic lead/response phrasing; no recorded melody or claimed text.
      for (var i = 0; i < 3; i++) {
        final speaking = (t % 12 < 4) ? i == 0 : i > 0;
        _at(c, s, .12 + i * .105, .81, .58, (c) {
          c.drawOval(
            Rect.fromCenter(
              center: const Offset(5, -103),
              width: 5,
              height: speaking ? 3.5 : 1,
            ),
            Paint()..color = const Color(_ink),
          );
        });
      }
    }
    if (scene == EstoniaPreset.songDance) {
      // Dancers belong to a separate stadium vignette, not under the song arch.
      final rect = Rect.fromLTWH(
        s.width * .04,
        s.height * .60,
        s.width * .54,
        s.height * .24,
      );
      c.save();
      c.clipRect(rect);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + t * math.pi * 2 / 60;
        final at = Offset(
          rect.center.dx + math.cos(a) * rect.width * .31,
          rect.center.dy + math.sin(a) * rect.height * .22,
        );
        c.save();
        c.translate(at.dx, at.dy);
        c.scale(s.shortestSide / 1900);
        _person(c, i.isEven ? _red : _pine);
        c.restore();
      }
      c.restore();
    }
  }

  static void _background(
    Canvas c,
    Size s,
    EstoniaPreset scene,
    EstoniaTimeOfDay lighting,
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
    c.drawRect(
      Rect.fromLTWH(0, s.height * .73, s.width, s.height * .27),
      Paint()
        ..color = Color(
          scene == EstoniaPreset.saaremaa || scene == EstoniaPreset.kihnu
              ? _sea
              : 0xffc2c6ad,
        ),
    );
    c.drawRect(
      Rect.fromLTWH(0, s.height * .87, s.width, s.height * .13),
      Paint()..color = const Color(0xffccbea5),
    );
    if (scene == EstoniaPreset.kihnu) {
      // Coastal community stands on the island shore, not in the sea band.
      c.drawPath(
        _poly([
          Offset(0, s.height * .76),
          Offset(s.width * .4, s.height * .78),
          Offset(s.width * .68, s.height * .77),
          Offset(s.width, s.height * .73),
          Offset(s.width, s.height),
          Offset(0, s.height),
        ]),
        Paint()..color = const Color(0xffccbea5),
      );
    }
    if (scene == EstoniaPreset.songDance) {
      // Explicitly separated song-ground and dance-stadium atmosphere panels.
      final song = Rect.fromLTWH(
        s.width * .04,
        s.height * .20,
        s.width * .34,
        s.height * .35,
      );
      c.drawRect(song, Paint()..color = const Color(0x22718d81));
      c.save();
      c.clipRect(song);
      c.translate(song.center.dx, song.bottom - song.height * .12);
      c.scale(math.min(song.width / 370, song.height / 240));
      _songArch(c);
      c.restore();
      final dance = Rect.fromLTWH(
        s.width * .04,
        s.height * .60,
        s.width * .54,
        s.height * .24,
      );
      c.drawRect(dance, Paint()..color = const Color(0xffb5c5a4));
      c.drawOval(
        dance.deflate(s.shortestSide * .02),
        Paint()..color = const Color(0xff8ea784),
      );
      c.drawRect(
        song,
        Paint()
          ..color = const Color(_ink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      c.drawRect(
        dance,
        Paint()
          ..color = const Color(_ink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    } else {
      c.save();
      c.translate(s.width * .23, s.height * .73);
      c.scale(_unit(s));
      switch (scene) {
        case EstoniaPreset.oldTown:
          _townHall(c);
        case EstoniaPreset.niguliste:
          _niguliste(c);
        case EstoniaPreset.tvTower:
          _tvTower(c);
        case EstoniaPreset.saaremaa:
          _windmill(c);
        case EstoniaPreset.kihnu:
          _kihnuVillage(c);
        case EstoniaPreset.setomaa:
          _setoFarm(c);
        case EstoniaPreset.songDance:
          break;
        case EstoniaPreset.montage:
          throw ArgumentError('montage contains postcards');
      }
      c.restore();
    }
    if (scene == EstoniaPreset.oldTown || scene == EstoniaPreset.niguliste) {
      final stroke = Paint()
        ..color = const Color(0x446a7063)
        ..strokeWidth = 1;
      for (var i = 0; i < 5; i++) {
        final y = s.height * (.76 + i * .023);
        c.drawLine(Offset(s.width * .03, y), Offset(s.width * .66, y), stroke);
        for (var j = 0; j < 7; j++) {
          final x = s.width * (.04 + j * .09 + (i % 2) * .025);
          c.drawLine(
            Offset(x, y),
            Offset(x - .01 * s.width, y + .022 * s.height),
            stroke,
          );
        }
      }
    }
    if (scene == EstoniaPreset.saaremaa) {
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
    if (scene == EstoniaPreset.setomaa) {
      for (var i = 0; i < 3; i++) {
        _at(c, s, .12 + i * .105, .81, .58, _setoWoman);
      }
    }
    _at(c, s, .93, .78, .82, (c) {
      if (scene == EstoniaPreset.kihnu) {
        _kihnuWoman(c);
      } else if (scene == EstoniaPreset.setomaa) {
        _setoWoman(c);
      } else {
        _person(c, scene == EstoniaPreset.songDance ? _red : _pine);
      }
    });
    if (scene == EstoniaPreset.kihnu) {
      _at(c, s, .15, .82, .6, _kihnuWoman);
      _at(c, s, .35, .82, .65, _loom);
    }
    _details(c, s, scene);
    c.restore();
    _illumination(c, s, scene, lighting);
  }

  static void _sky(Canvas c, Size s, EstoniaTimeOfDay lighting) {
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
    if (lighting == EstoniaTimeOfDay.daylight ||
        lighting == EstoniaTimeOfDay.sunset) {
      final center = Offset(
        s.width * .66,
        s.height * (lighting == EstoniaTimeOfDay.sunset ? .58 : .22),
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

  static void _tree(Canvas c) {
    _line(c, const Offset(0, 0), const Offset(0, -95), 0xff746b53, 5);
    for (var i = 0; i < 3; i++) {
      final y = -120 + i * 30.0;
      _shape(
        c,
        _poly([
          Offset(0, y),
          Offset(-30 - i * 12, y + 65),
          Offset(30 + i * 12, y + 65),
        ]),
        _pine,
      );
    }
  }

  static void _townHall(Canvas c) {
    _box(c, const Rect.fromLTWH(-145, -122, 300, 122), _stone);
    _masonry(c, const Rect.fromLTWH(-145, -122, 300, 122));
    _shape(
      c,
      _poly(const [
        Offset(-156, -122),
        Offset(-118, -194),
        Offset(111, -194),
        Offset(168, -122),
      ]),
      _roof,
    );
    for (var i = 0; i < 9; i++) {
      final x = -129 + i * 32.0;
      _shape(
        c,
        Path()
          ..moveTo(x, 0)
          ..lineTo(x, -47)
          ..quadraticBezierTo(x + 10, -68, x + 21, -47)
          ..lineTo(x + 21, 0)
          ..close(),
        0xff7c877d,
      );
      _window(c, x + 3, -106, 14, 30);
    }
    _box(c, const Rect.fromLTWH(-124, -240, 37, 240), 0xffd2c8ab);
    _shape(
      c,
      _poly(const [Offset(-134, -240), Offset(-105, -309), Offset(-77, -240)]),
      0xff6d8e82,
    );
    _box(c, const Rect.fromLTWH(-115, -327, 20, 22), _stone);
    _shape(
      c,
      _poly(const [Offset(-116, -327), Offset(-105, -353), Offset(-94, -327)]),
      _roof,
    );
    _line(c, const Offset(-105, -353), const Offset(-105, -370), _ink, 2);
    _line(c, const Offset(-111, -370), const Offset(-89, -370), _ink, 2);
    _oval(c, const Rect.fromLTWH(-111, -368, 7, 9), _gold);
    for (var i = 0; i < 2; i++) {
      _window(c, -114, -223 + i * 47, 17, 29);
    }
    // Nearby gables establish a square without borrowing a skyline photograph.
    _house(c, 183, -15, .55);
    _line(c, const Offset(-150, 0), const Offset(170, 0), _ink, 3);

    c.save();
    c.clipPath(
      _poly(const [
        Offset(-156, -122),
        Offset(-118, -194),
        Offset(111, -194),
        Offset(168, -122),
      ]),
    );
    for (var row = 0; row < 6; row++) {
      final yy = -132 - row * 9.0, half = 145 - row * 5.0;
      _detailLine(c, Offset(-half, yy), Offset(half + 10, yy), 0xffc68c6d, .8);
      for (var i = 0; i < 17; i++) {
        final x = -128 + i * 16.0 + (row.isEven ? 0 : 7);
        _detailLine(c, Offset(x, yy), Offset(x + 3, yy - 7), 0xff855d4a, .65);
      }
    }
    c.restore();
    for (var i = 0; i < 9; i++) {
      final x = -129 + i * 32.0;
      _detailLine(c, Offset(x - 3, -113), Offset(x + 20, -113), 0xffe0d4b8, 2);
      _detailLine(c, Offset(x + 10, -64), Offset(x + 10, -3), 0xffb1b19b, 1);
      _detailLine(c, Offset(x, -11), Offset(x + 21, -11), 0xffa5aa95, 1);
    }
    for (final y in [-237.0, -186.0, -132.0]) {
      _detailLine(c, Offset(-123, y), Offset(-88, y), 0xffeee0c2, 2);
    }
    for (var i = 0; i < 6; i++) {
      _detailLine(
        c,
        Offset(-115, -232 + i * 5.0),
        Offset(-98, -232 + i * 5.0),
        0xff687b72,
        1,
      );
    }
    _detailLine(c, const Offset(-151, 4), const Offset(173, 4), 0xffe0d3b5, 4);
  }

  static void _house(Canvas c, double x, double y, double scale) {
    c.save();
    c.translate(x, y);
    c.scale(scale);
    _box(c, const Rect.fromLTWH(-50, -100, 100, 100), 0xffd2bca0);
    _masonry(c, const Rect.fromLTWH(-50, -100, 100, 100));
    _shape(
      c,
      _poly(const [Offset(-57, -100), Offset(0, -159), Offset(57, -100)]),
      _roof,
    );
    _box(c, const Rect.fromLTWH(-12, -44, 24, 44), 0xff72766c);
    _window(c, -36, -82, 20, 24);
    _window(c, 17, -82, 20, 24);
    for (var row = 0; row < 5; row++) {
      final y = -107 - row * 9.0, half = 49 - row * 9.0;
      _detailLine(c, Offset(-half, y), Offset(half, y), 0xffbd8b6a, .8);
    }
    for (final x in [-36.0, 17.0]) {
      _detailLine(c, Offset(x - 3, -86), Offset(x + 24, -86), 0xffe9dabd, 2);
      _detailLine(c, Offset(x - 3, -55), Offset(x + 24, -55), 0xffb0a38b, 2);
      _detailLine(c, Offset(x, -70), Offset(x + 20, -70), 0xffddd2b8, .8);
    }
    _detailLine(c, const Offset(-6, -42), const Offset(-6, -2), 0xffaaa18b, 1);
    c.restore();
  }

  static void _niguliste(Canvas c) {
    _box(c, const Rect.fromLTWH(-150, -133, 276, 133), 0xffc6c1ab);
    _masonry(c, const Rect.fromLTWH(-150, -133, 276, 133));
    _shape(
      c,
      _poly(const [
        Offset(-163, -133),
        Offset(-93, -216),
        Offset(68, -216),
        Offset(140, -133),
      ]),
      0xff8c7763,
    );
    for (var i = 0; i < 6; i++) {
      final x = -130 + i * 42.0;
      _shape(
        c,
        Path()
          ..moveTo(x, -20)
          ..lineTo(x, -95)
          ..quadraticBezierTo(x + 12, -127, x + 24, -95)
          ..lineTo(x + 24, -20)
          ..close(),
        0xff6b8281,
      );
      _line(c, Offset(x + 12, -113), Offset(x + 12, -20), _paper, 1);
    }
    _box(c, const Rect.fromLTWH(-121, -260, 60, 260), 0xffd8d1b6);
    _window(c, -110, -238, 16, 45);
    _window(c, -89, -238, 16, 45);
    _shape(
      c,
      Path()
        ..moveTo(-131, -260)
        ..cubicTo(-131, -283, -105, -283, -102, -305)
        ..lineTo(-80, -305)
        ..cubicTo(-77, -283, -51, -283, -51, -260)
        ..close(),
      0xff759686,
    );
    _box(c, const Rect.fromLTWH(-102, -326, 22, 22), 0xffbfc9af);
    _shape(
      c,
      _poly(const [Offset(-107, -326), Offset(-91, -375), Offset(-74, -326)]),
      0xff759686,
    );
    _line(c, const Offset(-91, -375), const Offset(-91, -393), _ink);
    _line(c, const Offset(-97, -386), const Offset(-85, -386), _ink);

    c.save();
    c.clipPath(
      _poly(const [
        Offset(-163, -133),
        Offset(-93, -216),
        Offset(68, -216),
        Offset(140, -133),
      ]),
    );
    for (var row = 0; row < 7; row++) {
      final y = -141 - row * 10.0, half = 150 - row * 8.0;
      _detailLine(c, Offset(-half, y), Offset(half - 17, y), 0xffaa9278, .8);
    }
    c.restore();
    for (var i = 0; i < 6; i++) {
      final x = -130 + i * 42.0;
      _detailLine(c, Offset(x - 6, -123), Offset(x - 6, 0), 0xffe1d8bc, 3);
      _detailLine(c, Offset(x, -43), Offset(x + 24, -43), 0xffc3c6b0, 1);
      _detailLine(c, Offset(x + 12, -110), Offset(x + 4, -95), 0xffd1cdb7, .8);
      _detailLine(c, Offset(x + 12, -110), Offset(x + 20, -95), 0xffd1cdb7, .8);
    }
    for (final x in [-115.0, -67.0]) {
      _detailLine(c, Offset(x, -251), Offset(x, -4), 0xffb9b29b, 1);
    }
    for (var i = 0; i < 5; i++) {
      _detailLine(
        c,
        Offset(-108, -229 + i * 6.0),
        Offset(-76, -229 + i * 6.0),
        0xff9aa99b,
        1,
      );
    }
    _detailLine(
      c,
      const Offset(-102, -326),
      const Offset(-91, -372),
      0xffa9bfab,
      1,
    );
    _detailLine(
      c,
      const Offset(-80, -326),
      const Offset(-91, -372),
      0xff4c7067,
      1,
    );
  }

  static void _tvTower(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-30, 0),
        Offset(-13, -256),
        Offset(13, -256),
        Offset(30, 0),
      ]),
      0xffc8cec0,
    );
    _shape(
      c,
      _poly(const [
        Offset(-13, -245),
        Offset(-74, -287),
        Offset(74, -287),
        Offset(13, -245),
      ]),
      0xff9fafa5,
    );
    _oval(c, const Rect.fromLTWH(-76, -302, 152, 28), 0xffc1cbbd);
    _box(c, const Rect.fromLTWH(-66, -302, 132, 14), 0xff627f82);
    _line(c, const Offset(0, -302), const Offset(0, -384), _ink, 5);
    _line(c, const Offset(0, -384), const Offset(0, -408), _roof, 3);
    for (var i = 0; i < 8; i++) {
      _oval(c, Rect.fromLTWH(-7, -235 + i * 24, 5, 7), 0xff78918d);
      _oval(c, Rect.fromLTWH(2, -235 + i * 24, 5, 7), 0xff78918d);
    }
    for (final x in [-132.0, 127.0]) {
      c.save();
      c.translate(x, 0);
      c.scale(.65);
      _tree(c);
      c.restore();
    }
    _box(c, const Rect.fromLTWH(-51, -13, 102, 13), _stone);

    for (var i = 0; i < 18; i++) {
      final x = -62 + i * 7.0;
      _detailLine(c, Offset(x, -301), Offset(x, -289), 0xffd3ddd2, 1);
    }
    _detailLine(
      c,
      const Offset(-66, -287),
      const Offset(66, -287),
      0xff6a868a,
      2,
    );
    for (var i = 0; i < 5; i++) {
      final y = -320 - i * 13.0;
      _detailLine(c, Offset(-4, y), Offset(4, y), 0xffadbab2, .8);
    }
    for (var i = 0; i < 4; i++) {
      _detailLine(
        c,
        Offset(-25 + i * 15.0, -12),
        Offset(-18 + i * 15.0, -4),
        0xffe4ddc4,
        1,
      );
    }
  }

  static void _windmill(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-73, 0),
        Offset(-68, -180),
        Offset(-32, -219),
        Offset(17, -194),
        Offset(23, 0),
      ]),
      0xff9f8061,
    );
    _shape(
      c,
      _poly(const [Offset(-85, -178), Offset(-28, -241), Offset(35, -178)]),
      0xff77674f,
    );
    for (var i = 0; i < 8; i++) {
      _line(
        c,
        Offset(-65, -160 + i * 20),
        Offset(18, -160 + i * 20),
        0xff746e59,
        1,
      );
    }
    _box(c, const Rect.fromLTWH(-42, -66, 27, 66), 0xff657268);
    _line(c, const Offset(-20, -24), const Offset(65, 13), _ink, 5);
    _line(c, const Offset(65, 13), const Offset(93, 13), _ink, 4);
    for (final x in [-160.0, 140.0]) {
      c.save();
      c.translate(x, 0);
      c.scale(.55);
      _tree(c);
      c.restore();
    }
    _house(c, 124, 3, .6);

    for (var i = 0; i < 10; i++) {
      final x = -62 + i * 8.0;
      _detailLine(c, Offset(x, -165), Offset(x, -2), 0x55726350, .8);
    }
    for (var i = 0; i < 7; i++) {
      final y = -72 + i * 10.0;
      _detailLine(c, Offset(-40, y), Offset(-18, y), 0xff8b8469, 1);
    }
    for (var i = 0; i < 7; i++) {
      final x = -74 + i * 14.0;
      _detailLine(
        c,
        Offset(x, -181),
        Offset(-28 + (x + 28) * .2, -233),
        0xffa49272,
        1,
      );
    }
  }

  static void _drawRotor(Canvas c) {
    for (var i = 0; i < 4; i++) {
      c.save();
      c.rotate(i * math.pi / 2);
      _box(c, const Rect.fromLTWH(-5, -130, 10, 135), 0xff7a6e53);
      _box(c, const Rect.fromLTWH(5, -130, 27, 88), 0xffd3c4a0);
      for (var j = 0; j < 6; j++) {
        _line(c, Offset(5, -123 + j * 14), Offset(32, -123 + j * 14), _ink, 1);
      }
      c.restore();
    }
    _oval(c, const Rect.fromLTWH(-12, -12, 24, 24), _gold);
  }

  static void _kihnuVillage(Canvas c) {
    _house(c, -70, 0, .95);
    _house(c, 100, 8, .75);
    for (final x in [-170.0, 160.0]) {
      c.save();
      c.translate(x, 0);
      c.scale(.8);
      _tree(c);
      c.restore();
    }
    _line(c, const Offset(-183, 18), const Offset(175, 18), 0xffe6d4ae, 12);
    // A coastal craft setting, distinct from the inland Seto farm/choir.
    _box(c, const Rect.fromLTWH(-22, -45, 42, 45), 0xffa28564);
    for (var i = 0; i < 6; i++) {
      _line(c, Offset(-18 + i * 6, -42), Offset(-18 + i * 6, 0), _red, 2);
    }
  }

  static void _setoFarm(Canvas c) {
    _box(c, const Rect.fromLTWH(-160, -116, 305, 116), 0xff9e8a68);
    _shape(
      c,
      _poly(const [
        Offset(-177, -116),
        Offset(-112, -185),
        Offset(88, -185),
        Offset(162, -116),
      ]),
      0xff85705b,
    );
    for (var i = 0; i < 7; i++) {
      _line(
        c,
        Offset(-153, -106 + i * 16),
        Offset(138, -106 + i * 16),
        0xff7c735b,
        1,
      );
    }
    _box(c, const Rect.fromLTWH(-23, -80, 46, 80), 0xff586c5d);
    _window(c, -132, -91, 37, 38);
    _window(c, 71, -91, 37, 38);
    _box(c, const Rect.fromLTWH(165, -70, 8, 90), _stone);
    _line(c, const Offset(169, -70), const Offset(169, -104), _ink);
    _line(c, const Offset(153, -92), const Offset(185, -92), _ink);
    _line(c, const Offset(-178, 17), const Offset(156, 17), _pine, 9);

    for (var i = 0; i < 22; i++) {
      final x = -164 + i * 15.0;
      _detailLine(
        c,
        Offset(x, -121),
        Offset(-15 + (x + 15) * .64, -179),
        0xffa18d6f,
        1,
      );
    }
    for (final x in [-132.0, 71.0]) {
      _detailLine(c, Offset(x - 4, -96), Offset(x + 42, -96), 0xffd2c2a4, 3);
      _detailLine(c, Offset(x - 4, -48), Offset(x + 42, -48), 0xffd2c2a4, 3);
      _detailLine(c, Offset(x, -72), Offset(x + 37, -72), 0xffd7cbae, 1);
    }
    for (var i = 0; i < 6; i++) {
      _detailLine(
        c,
        Offset(-19 + i * 7.0, -76),
        Offset(-19 + i * 7.0, -2),
        0xff7c8068,
        .8,
      );
    }
  }

  static void _songArch(Canvas c) {
    final arch = Path()
      ..moveTo(-175, 0)
      ..cubicTo(-160, -210, 135, -210, 177, 0)
      ..lineTo(148, 0)
      ..cubicTo(110, -145, -108, -145, -146, 0)
      ..close();
    _shape(c, arch, 0xffd6d3bc);
    for (var i = 0; i < 11; i++) {
      final x = -150 + i * 30.0;
      _line(
        c,
        Offset(x, 0),
        Offset(x * .78, -135 + math.pow((x / 150), 2) * 75),
        0xff87988c,
        1,
      );
    }
    for (var row = 0; row < 3; row++) {
      for (var i = 0; i < 12; i++) {
        c.save();
        c.translate(-126 + i * 23, -12 - row * 23);
        c.scale(.16);
        _person(c, i.isEven ? _pine : _red);
        c.restore();
      }
    }
    _line(c, const Offset(-183, 10), const Offset(182, 10), _ink, 3);

    for (var i = 0; i < 17; i++) {
      final x = -145 + i * 18.0, y = -135 * (1 - (x / 160) * (x / 160));
      _detailLine(c, Offset(x, y), Offset(x * .92, y + 12), 0xffb3b8a6, 1);
    }
    for (var row = 0; row < 3; row++) {
      _detailLine(
        c,
        Offset(-128, -5 - row * 6.0),
        Offset(130, -5 - row * 6.0),
        0xff9ba78f,
        1,
      );
    }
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

  static void _kihnuWoman(Canvas c) {
    _line(c, const Offset(-12, 10), const Offset(-12, 42), _paper, 9);
    _line(c, const Offset(12, 10), const Offset(12, 42), _paper, 9);
    _line(c, const Offset(-16, 43), const Offset(-5, 43), _ink, 6);
    _line(c, const Offset(7, 43), const Offset(20, 43), _ink, 6);
    _shape(
      c,
      _poly(const [
        Offset(-21, -47),
        Offset(21, -47),
        Offset(35, 12),
        Offset(-34, 12),
      ]),
      _red,
    );
    // Invented fine vertical stripes, not a copied lifecycle/status pattern.
    for (var i = 0; i < 9; i++) {
      _line(
        c,
        Offset(-18 + i * 4.5, -43),
        Offset(-29 + i * 7, 9),
        i % 3 == 0 ? _gold : _paper,
        1,
      );
    }
    _box(c, const Rect.fromLTWH(-23, -88, 46, 42), _paper);
    _line(c, const Offset(-17, -83), const Offset(-17, -53), _sea, 2);
    _line(c, const Offset(16, -83), const Offset(16, -53), _red, 2);
    _head(c);
    _shape(
      c,
      _poly(const [
        Offset(-22, -121),
        Offset(0, -141),
        Offset(23, -122),
        Offset(22, -97),
        Offset(12, -113),
        Offset(-12, -113),
        Offset(-22, -97),
      ]),
      _roof,
    );
    _line(c, const Offset(-24, -75), const Offset(-26, -46), _paper, 7);
    _line(c, const Offset(24, -75), const Offset(26, -46), _paper, 7);
  }

  static void _setoWoman(Canvas c) {
    // Separate red/white embroidered blouse, dark overdress/apron and silver.
    _line(c, const Offset(-12, 10), const Offset(-12, 43), _ink, 8);
    _line(c, const Offset(12, 10), const Offset(12, 43), _ink, 8);
    _shape(
      c,
      _poly(const [
        Offset(-22, -53),
        Offset(22, -53),
        Offset(33, 16),
        Offset(-32, 16),
      ]),
      0xff3f4846,
    );
    _box(c, const Rect.fromLTWH(-14, -49, 28, 61), _paper);
    _line(c, const Offset(-12, 5), const Offset(12, 5), _red, 5);
    _box(c, const Rect.fromLTWH(-25, -91, 50, 39), _paper);
    for (final x in [-20.0, 19.0]) {
      _line(c, Offset(x, -86), Offset(x, -56), _red, 6);
      for (var i = 0; i < 4; i++) {
        _line(
          c,
          Offset(x - 3, -82 + i * 7),
          Offset(x + 3, -78 + i * 7),
          _paper,
          1,
        );
      }
    }
    _head(c);
    _shape(
      c,
      _poly(const [
        Offset(-21, -126),
        Offset(17, -127),
        Offset(24, -112),
        Offset(-22, -112),
      ]),
      _red,
    );
    _line(c, const Offset(-20, -125), const Offset(18, -125), _paper, 3);
    _shape(
      c,
      _poly(const [
        Offset(-13, -77),
        Offset(0, -91),
        Offset(15, -77),
        Offset(0, -60),
      ]),
      _silver,
      1,
    );
    for (var i = 0; i < 7; i++) {
      _oval(
        c,
        Rect.fromLTWH(-21 + i * 6, -64 + math.sin(i / 6 * math.pi) * 10, 5, 5),
        _silver,
      );
    }
    _line(c, const Offset(-25, -75), const Offset(-30, -41), _paper, 7);
    _line(c, const Offset(25, -75), const Offset(30, -41), _paper, 7);
  }

  static void _loom(Canvas c) {
    _box(c, const Rect.fromLTWH(-49, -99, 8, 141), 0xff967453);
    _box(c, const Rect.fromLTWH(41, -99, 8, 141), 0xff967453);
    _box(c, const Rect.fromLTWH(-48, -98, 96, 10), 0xff967453);
    _box(c, const Rect.fromLTWH(-37, -85, 74, 93), _red);
    for (var i = 0; i < 10; i++) {
      _line(
        c,
        Offset(-32 + i * 7, -84),
        Offset(-32 + i * 7, 8),
        i % 3 == 0 ? _gold : _paper,
        2,
      );
    }
    _line(c, const Offset(-43, 12), const Offset(45, 12), _ink, 4);
  }

  static void _drawFerry(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-150, -12),
        Offset(150, -12),
        Offset(119, 28),
        Offset(-111, 28),
      ]),
      0xfff0ebd9,
    );
    _box(c, const Rect.fromLTWH(-101, -52, 185, 39), 0xffdedec9);
    _box(c, const Rect.fromLTWH(36, -86, 55, 34), 0xffdedec9);
    _line(c, const Offset(-137, 5), const Offset(133, 5), _sea, 6);
    for (var i = 0; i < 8; i++) {
      _window(c, -91 + i * 23, -42, 14, 17);
    }
    _window(c, 48, -78, 29, 18);
    _line(c, const Offset(63, -86), const Offset(63, -123), _ink, 3);
    _line(c, const Offset(51, -109), const Offset(75, -109), _ink, 2);
    _box(c, const Rect.fromLTWH(-38, -65, 38, 12), _red);
    _line(c, const Offset(-133, -13), const Offset(-133, -39), _ink, 2);
    _line(c, const Offset(-146, -39), const Offset(-106, -39), _ink, 2);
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

  static void _details(Canvas c, Size s, EstoniaPreset scene) {
    if (scene == EstoniaPreset.kihnu || scene == EstoniaPreset.setomaa) {
      for (var i = 0; i < 12; i++) {
        final x = s.width * (.03 + i * .045);
        _detailLine(
          c,
          Offset(x, s.height * .85),
          Offset(x + 3, s.height * .835),
          0xff77866b,
          1,
        );
      }
    }
  }

  static void _illumination(
    Canvas c,
    Size s,
    EstoniaPreset scene,
    EstoniaTimeOfDay light,
  ) {
    if (!light.lampsOn) return;
    c.save();
    c.translate(s.width * .23, s.height * .73);
    c.scale(_unit(s));
    switch (scene) {
      case EstoniaPreset.oldTown:
        for (var i = 0; i < 9; i++) {
          if (i % 3 != 0) _pane(c, -126 + i * 32.0, -106, 14, 30);
        }
      case EstoniaPreset.niguliste:
        for (var i = 0; i < 6; i++) {
          if (i.isEven) _pane(c, -124 + i * 42.0, -89, 12, 43);
        }
      case EstoniaPreset.tvTower:
        _detailLine(
          c,
          const Offset(-65, -294),
          const Offset(65, -294),
          0xffedce98,
          2,
        );
      case EstoniaPreset.setomaa:
        _pane(c, -132, -91, 37, 38);
        _pane(c, 71, -91, 37, 38);
      case EstoniaPreset.kihnu:
        for (final house in [(-70.0, 0.0, .95), (100.0, 8.0, .75)]) {
          c.save();
          c.translate(house.$1, house.$2);
          c.scale(house.$3);
          _pane(c, -36, -82, 20, 24);
          _pane(c, 17, -82, 20, 24);
          c.restore();
        }
      case EstoniaPreset.saaremaa:
        c.save();
        c.translate(124, 3);
        c.scale(.6);
        _pane(c, -36, -82, 20, 24);
        c.restore();
      case EstoniaPreset.songDance:
        break;
      case EstoniaPreset.montage:
        break;
    }
    c.restore();
    if (scene == EstoniaPreset.oldTown || scene == EstoniaPreset.niguliste) {
      _lamps(c, s, light);
    }
  }

  static void _lamps(Canvas c, Size s, EstoniaTimeOfDay light) {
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
    _ferry.dispose();
    _rotor.dispose();
  }
}
