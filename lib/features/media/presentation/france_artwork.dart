import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/france_theme.dart';
import '../application/host_motion.dart';
import '../application/scene_contract.dart';
import 'host_rig.dart';

const _ink = FranceColors.ink, _paper = FranceColors.paper;
const _stone = FranceColors.stone, _roof = FranceColors.roof;
const _pine = FranceColors.pine;
const _red = FranceColors.red, _gold = FranceColors.gold;
const _lavender = FranceColors.lavender;

/// Separate regional artwork, with seven size-bound scenery pictures and two
/// reusable basket/cart cut-outs. No cached frame history or growing size cache.
final class FranceArtwork {
  FranceArtwork() {
    _basket = _record(_drawBasket);
    _cart = _record(_drawCart);
  }
  final host = HostArtwork(franceContent[FrancePreset.eiffel]!.skin);
  late final ui.Picture _basket, _cart;
  final _scenery = <FrancePreset, ui.Picture>{};
  final _effect = Paint();
  Size? _size;
  FranceTimeOfDay? _lighting;
  bool _disposed = false;
  int sceneryBuilds = 0;
  int get pictureCount => _scenery.length + (_disposed ? 0 : 2);
  int get approximatePictureBytes => _disposed
      ? 0
      : [
          ..._scenery.values,
          _basket,
          _cart,
        ].fold(0, (n, p) => n + p.approximateBytesUsed);
  Future<void> prepare() => host.prepare();
  static ui.Picture _record(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording();
  }

  void _prepareSize(Size size, FranceTimeOfDay lighting) {
    assert(!_disposed);
    if (_size == size && _lighting == lighting) return;
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _size = size;
    _lighting = lighting;
    for (final scene in franceLeaves) {
      _scenery[scene] = _record((c) => _background(c, size, scene, lighting));
      sceneryBuilds++;
    }
  }

  void paint(
    Canvas c,
    Size size,
    FrancePreset preset,
    SceneRole role,
    double seconds, {
    double? ambientSeconds,
    FranceTimeOfDay timeOfDay = FranceTimeOfDay.daylight,
  }) {
    if (size.isEmpty) return;
    _prepareSize(size, timeOfDay);
    final world = role == SceneRole.poster ? 0.0 : ambientSeconds ?? seconds;
    c.save();
    c.clipRect(Offset.zero & size);
    if (preset == FrancePreset.montage && role == SceneRole.poster) {
      c.drawColor(const Color(_paper), BlendMode.src);
      final portrait = size.height > size.width, columns = portrait ? 2 : 4;
      final card = Size(
        size.width * (portrait ? .43 : .22),
        size.height * (portrait ? .13 : .25),
      );
      for (var i = 0; i < franceLeaves.length; i++) {
        c.save();
        c.translate(
          size.width * (.03 + (i % columns) * (portrait ? .50 : .245)),
          size.height * (.04 + (i ~/ columns) * (portrait ? .17 : .31)),
        );
        c.clipRect(Offset.zero & card);
        _background(c, card, franceLeaves[i], timeOfDay);
        _motion(c, card, franceLeaves[i], 0);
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
      final story = franceMoment(preset, world);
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
    final shift = franceHostShift(preset, role, seconds, size);
    c.translate(shift.dx, shift.dy);
    paintHost(
      c,
      size,
      host,
      franceRigPose(francePose(preset, role, seconds)),
      geometry: franceContent[preset]!.geometry,
    );
    final pose = francePose(preset, role, seconds);
    if (pose.holdingGift) _paintBasket(c, size, preset, pose);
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

  void _scene(Canvas c, Size s, FrancePreset scene, double seconds) {
    c.drawPicture(_scenery[scene]!);
    _motion(c, s, scene, seconds);
  }

  static double _unit(Size s) =>
      math.min(s.shortestSide / 700, s.width * .44 / 500);
  void _paintBasket(Canvas c, Size size, FrancePreset preset, HostPose pose) {
    final geometry = franceContent[preset]!.geometry;
    final at = geometry.project(geometry.anchors[SceneAnchor.host]!, size);
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(size.shortestSide / 1050);
    if (pose.view == HostView.profile) c.scale(.72, 1);
    if (pose.view == HostView.threeQuarter) c.scale(.94, 1);
    c.translate(pose.x, pose.bob);
    c.rotate(pose.lean);
    // Rig-v1 right shoulder, upper-arm length, elbow and hand/gift attachment.
    c.translate(26, -78);
    c.rotate(pose.rightShoulder);
    c.translate(0, 35);
    c.rotate(pose.rightElbow);
    c.translate(0, 40);
    // The hand carries the handle; basket hangs level as the forearm offers it.
    c.rotate(-pose.lean - pose.rightShoulder - pose.rightElbow);
    c.drawPicture(_basket);
    c.restore();
  }

  void _motion(Canvas c, Size s, FrancePreset scene, double seconds) {
    final t = seconds % 60;
    for (var i = 0; i < 3; i++) {
      final p =
          (t / 60 + i / 3 + franceContent[scene]!.seeds.overlay % 19 / 19) % 1;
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
    if (scene == FrancePreset.harvest) {
      c.save();
      c.translate(s.width * franceCartX(t), s.height * .82);
      c.scale(math.min(s.shortestSide / 1050, s.width * .22 / 240));
      c.drawPicture(_cart);
      for (final x in [-67.0, 65.0]) {
        final a = t * math.pi / 5;
        for (var i = 0; i < 4; i++) {
          final angle = a + i * math.pi / 2;
          _line(
            c,
            Offset(x, 18),
            Offset(x + 21 * math.cos(angle), 18 + 21 * math.sin(angle)),
            _stone,
            2,
          );
        }
      }
      c.restore();
    }
    if (scene == FrancePreset.festival) {
      _at(c, s, .31, .81, .72, (c) {
        final dy = math.sin(t * math.pi / 3) * 3;
        _line(c, const Offset(22, -75), Offset(48, -45 + dy), 0xffc99e7f, 6);
        _line(c, Offset(48, -45 + dy), Offset(63, -68 + dy), _ink, 2);
      });
    }
    if (scene == FrancePreset.provence) {
      for (var i = 0; i < 21; i++) {
        final x = s.width * (.065 + i * .015),
            sway = math.sin(t * math.pi / 5 + i) * s.shortestSide * .002;
        final bottom = Offset(x, s.height * .84);
        _line(c, bottom, Offset(x + sway, s.height * .79), _pine, 1);
        for (final sign in [-1.0, 1.0]) {
          final tip = Offset(
            x + sway + sign * s.shortestSide * .006,
            s.height * .805,
          );
          _line(c, bottom - Offset(0, s.height * .012), tip, _pine, .7);
          c.drawOval(
            Rect.fromCenter(
              center: tip,
              width: s.shortestSide * .005,
              height: s.shortestSide * .014,
            ),
            Paint()..color = const Color(0xffa08bb8),
          );
        }
        c.drawOval(
          Rect.fromCenter(
            center: Offset(x + sway, s.height * .79),
            width: s.shortestSide * .007,
            height: s.shortestSide * .022,
          ),
          Paint()..color = const Color(_lavender),
        );
      }
    }
  }

  static void _background(
    Canvas c,
    Size s,
    FrancePreset scene,
    FranceTimeOfDay lighting,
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
    if (lighting == FranceTimeOfDay.daylight ||
        lighting == FranceTimeOfDay.sunset) {
      final center = Offset(
        s.width * .66,
        s.height * (lighting == FranceTimeOfDay.sunset ? .58 : .22),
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
    // Low distant roofline leaves the shared text/control region quiet.
    if ([
      FrancePreset.eiffel,
      FrancePreset.louvre,
      FrancePreset.arc,
    ].contains(scene)) {
      for (var i = 0; i < 14; i++) {
        final x = s.width * i / 30;
        final h = s.height * (.024 + (i % 3) * .007);
        c.drawRect(
          Rect.fromLTWH(x, s.height * .73 - h, s.width / 32, h),
          Paint()..color = Color.lerp(lighting.ground, lighting.skyTop, .26)!,
        );
        if (lighting.lampsOn) {
          c.drawRect(
            Rect.fromLTWH(
              x + s.width * .005,
              s.height * .73 - h * .65,
              s.width * .003,
              s.height * .004,
            ),
            Paint()..color = const Color(0xaaffd49a),
          );
        }
      }
    }
    // Original perspective paving and planted margins, below the quiet region.
    for (var i = 0; i < 6; i++) {
      final y = s.height * (.75 + i * i * .004);
      _line(c, Offset(0, y), Offset(s.width * .56, y), 0x28706d65, .8);
      _line(
        c,
        Offset(s.width * .23, s.height * .73),
        Offset(s.width * (-.22 + i * .16), s.height * .87),
        0x28706d65,
        .8,
      );
    }
    c.saveLayer(
      Offset.zero & s,
      Paint()
        ..colorFilter = ColorFilter.mode(
          lighting.materialTint,
          BlendMode.modulate,
        ),
    );
    if (scene == FrancePreset.harvest) {
      for (var row = 0; row < 4; row++) {
        final y = s.height * (.75 + row * .026);
        _line(
          c,
          Offset(s.width * .02, y),
          Offset(s.width * .59, y),
          0xff8e9876,
          5,
        );
      }
    }
    if (scene == FrancePreset.loire) {
      c.drawPath(
        _poly([
          Offset(s.width * .3, s.height * .73),
          Offset(s.width * .4, s.height * .73),
          Offset(s.width * .88, s.height * .87),
          Offset(s.width * .66, s.height * .87),
        ]),
        Paint()..color = const Color(0xffd1c5aa),
      );
    }
    c.save();
    c.translate(s.width * .23, s.height * .73);
    c.scale(_unit(s));
    switch (scene) {
      case FrancePreset.eiffel:
        _eiffel(c);
      case FrancePreset.louvre:
        _louvre(c, lighting);
      case FrancePreset.arc:
        _arc(c);
      case FrancePreset.loire:
        _chateau(c, lighting);
      case FrancePreset.provence:
        _market(c, lighting);
      case FrancePreset.harvest:
        _vineyard(c);
      case FrancePreset.festival:
        _festivalSquare(c, lighting);
      case FrancePreset.montage:
        throw ArgumentError('montage contains postcards');
    }
    c.restore();
    if (scene == FrancePreset.festival) {
      _at(c, s, .31, .81, .72, _tambourinaire);
      _at(c, s, .10, .82, .62, (c) => _person(c, _red));
      _at(c, s, .52, .83, .68, _foodTable);
    }
    if (scene == FrancePreset.loire) {
      _at(c, s, .58, .78, .82, _guitarist);
    }
    _at(
      c,
      s,
      .93,
      .78,
      .82,
      (c) => scene == FrancePreset.loire
          ? _violinist(c)
          : _person(c, scene == FrancePreset.provence ? _lavender : _pine),
    );
    c.restore();
    _windowLights(c, s, scene, lighting);
    _streetLights(c, s, scene, lighting);
  }

  static void _windowLights(
    Canvas c,
    Size size,
    FrancePreset scene,
    FranceTimeOfDay light,
  ) {
    if (!light.lampsOn) return;
    c.save();
    c.translate(size.width * .23, size.height * .73);
    c.scale(_unit(size));
    void pane(double x, double y, double w, double h) {
      final center = Offset(x + w / 2, y + h / 2), r = math.max(w, h) * .8;
      c.drawCircle(
        center,
        r,
        Paint()
          ..shader = ui.Gradient.radial(center, r, [
            const Color(0x20ffd490),
            const Color(0x00ffd490),
          ]),
      );
      c.drawRect(
        Rect.fromLTWH(x + 1, y + 1, w - 2, h - 2),
        Paint()..color = const Color(0xffedc382),
      );
      _line(c, Offset(x + w / 2, y), Offset(x + w / 2, y + h), 0xff8c806f, .8);
      _line(
        c,
        Offset(x, y + h * .43),
        Offset(x + w, y + h * .43),
        0xffa39476,
        .8,
      );
    }

    if (scene == FrancePreset.louvre) {
      // Emissive panes are drawn after the material tint and behind the glass.
      final mask = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(const Rect.fromLTWH(-600, -600, 1200, 1200))
        ..addPolygon(const [
          Offset(-119, 52),
          Offset(8, -122),
          Offset(145, 42),
          Offset(40, 78),
        ], true);
      c.save();
      c.clipPath(mask);
      for (final wing in [
        (-230.0, 185.0, 158.0),
        (45.0, 185.0, 158.0),
        (-46.0, 92.0, 190.0),
      ]) {
        final bays = (wing.$2 / 25).floor();
        for (var i = 0; i < bays; i++) {
          final x = wing.$1 + 10 + i * (wing.$2 - 18) / bays;
          for (var row = 0; row < 2; row++) {
            if ((i + row) % 3 != 0) pane(x, -wing.$3 + 25 + row * 36, 11, 22);
          }
          if (i.isEven) pane(x + 3, -wing.$3 - 17, 6, 9);
        }
      }
      c.restore();
      _line(c, const Offset(-112, 56), const Offset(38, 81), 0xffffd49b, 1.8);
      _line(c, const Offset(43, 81), const Offset(148, 45), 0xffffd49b, 1.8);
    }
    if (scene == FrancePreset.loire) {
      for (final x in [-152.0, 122.0]) {
        for (var i = 0; i < 3; i++) {
          pane(x + 13, -158 + i * 50, 14, 27);
        }
      }
      for (var i = 0; i < 5; i++) {
        final x = -106 + i * 48.0;
        pane(x, -109, 20, 37);
        pane(x, -58, 20, 36);
      }
    }
    if (scene == FrancePreset.festival) {
      for (final house in [(-111.0, -17.0, .95), (54.0, -8.0, 1.15)]) {
        c.save();
        c.translate(house.$1, house.$2);
        c.scale(house.$3);
        pane(-36, -65, 20, 25);
        pane(16, -65, 20, 25);
        c.restore();
      }
    }
    c.restore();
  }

  static void _streetLights(
    Canvas c,
    Size s,
    FrancePreset scene,
    FranceTimeOfDay lighting,
  ) {
    final urban =
        scene == FrancePreset.eiffel ||
        scene == FrancePreset.louvre ||
        scene == FrancePreset.arc;
    final positions = urban ? [.045, .48] : [.045, .45];
    for (final x in positions) {
      final base = Offset(s.width * x, s.height * .855);
      final top = base - Offset(0, s.shortestSide * .16);
      if (lighting.lampsOn) {
        final radius = s.shortestSide * .075;
        c.drawCircle(
          top,
          radius,
          Paint()
            ..shader = ui.Gradient.radial(top, radius, [
              const Color(0x65ffd392),
              const Color(0x00ffd392),
            ]),
        );
        c.drawOval(
          Rect.fromCenter(
            center: base,
            width: radius * 1.6,
            height: radius * .23,
          ),
          Paint()..color = const Color(0x40f5c27b),
        );
      }
      _line(c, base, top, 0xff35454b, s.shortestSide * .003);
      _line(
        c,
        base - const Offset(5, 0),
        base + const Offset(5, 0),
        0xff35454b,
        2,
      );
      final w = s.shortestSide * .012, h = s.shortestSide * .023;
      _shape(
        c,
        _poly([
          top + Offset(-w, -h),
          top + Offset(w, -h),
          top + Offset(w * .7, 0),
          top + Offset(-w * .7, 0),
        ]),
        lighting.lampsOn ? 0xffffdba0 : 0xffc5d0ca,
        1,
      );
      _line(
        c,
        top + Offset(-w * 1.3, -h),
        top + Offset(0, -h * 1.4),
        0xff35454b,
        1.5,
      );
      _line(
        c,
        top + Offset(0, -h * 1.4),
        top + Offset(w * 1.3, -h),
        0xff35454b,
        1.5,
      );
    }
    if (scene == FrancePreset.festival && lighting.lampsOn) {
      _at(c, s, .23, .73, 1, (c) {
        for (var i = 0; i < 9; i++) {
          final p = Offset(-178 + i * 42.0, -181);
          c.drawCircle(
            p,
            9,
            Paint()
              ..shader = ui.Gradient.radial(p, 9, [
                const Color(0x88ffcf81),
                const Color(0x00ffcf81),
              ]),
          );
          c.drawCircle(p, 2, Paint()..color = const Color(0xffffd99b));
        }
      });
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
    bool lit = false,
  ]) {
    _box(c, Rect.fromLTWH(x - 2, y - 2, w + 4, h + 4), 0xffe5d7bb);
    _box(c, Rect.fromLTWH(x, y, w, h), lit ? 0xffffd394 : 0xff526b78);
    _line(c, Offset(x, y + h * .43), Offset(x + w, y + h * .43), _paper, .8);
    _line(
      c,
      Offset(x - 3, y + h + 3),
      Offset(x + w + 3, y + h + 3),
      0xff9d927d,
      1.5,
    );
    _line(c, Offset(x + w / 2, y), Offset(x + w / 2, y + h), _paper, 1);
  }

  static void _eiffel(Canvas c) {
    // Original open ironwork; no tower light show, beacon or sparkle pattern.
    const iron = 0xff685947, highlight = 0xffb69b74;
    const ys = [0.0, -65.0, -116.0, -178.0, -232.0, -301.0, -371.0, -402.0];
    const outer = [144.0, 111.0, 82.0, 58.0, 38.0, 24.0, 13.0, 7.0];
    const inner = [103.0, 77.0, 55.0, 36.0, 23.0, 13.0, 6.0, 2.0];
    // Rear legs give the structure depth without filling its central opening.
    for (final sign in [-1.0, 1.0]) {
      _line(c, Offset(sign * 108, -3), Offset(sign * 27, -231), 0xffa9997c, 5);
    }
    for (final sign in [-1.0, 1.0]) {
      final panel = _poly([
        for (var i = 0; i < ys.length; i++) Offset(sign * outer[i], ys[i]),
        for (var i = ys.length - 1; i >= 0; i--) Offset(sign * inner[i], ys[i]),
      ]);
      c.drawPath(panel, Paint()..color = const Color(0x2285755a));
      c.save();
      c.clipPath(panel);
      for (var i = 0; i < ys.length - 1; i++) {
        const pieces = 3;
        for (var j = 0; j < pieces; j++) {
          final p = j / pieces, q = (j + 1) / pieces;
          final y = ys[i] + (ys[i + 1] - ys[i]) * p;
          final yy = ys[i] + (ys[i + 1] - ys[i]) * q;
          final a = outer[i] + (outer[i + 1] - outer[i]) * p;
          final b = inner[i] + (inner[i + 1] - inner[i]) * p;
          final aa = outer[i] + (outer[i + 1] - outer[i]) * q;
          final bb = inner[i] + (inner[i + 1] - inner[i]) * q;
          _line(c, Offset(sign * a, y), Offset(sign * bb, yy), iron, 1.7);
          _line(c, Offset(sign * b, y), Offset(sign * aa, yy), iron, 1.7);
          _line(c, Offset(sign * a, y), Offset(sign * b, y), highlight, 1.2);
          c.drawCircle(
            Offset(sign * ((a + b) / 2), y),
            1,
            Paint()..color = const Color(iron),
          );
        }
      }
      c.restore();
      for (var i = 0; i < ys.length - 1; i++) {
        _line(
          c,
          Offset(sign * outer[i], ys[i]),
          Offset(sign * outer[i + 1], ys[i + 1]),
          iron,
          3,
        );
        _line(
          c,
          Offset(sign * inner[i], ys[i]),
          Offset(sign * inner[i + 1], ys[i + 1]),
          iron,
          2.5,
        );
        _line(
          c,
          Offset(sign * (outer[i] - 4), ys[i]),
          Offset(sign * (outer[i + 1] - 2), ys[i + 1]),
          highlight,
          .9,
        );
      }
      _box(c, Rect.fromLTWH(sign < 0 ? -153 : 95, -1, 59, 9), 0xffb6a48a);
    }
    final arch = Path()
      ..moveTo(-105, -4)
      ..cubicTo(-72, -105, 72, -105, 105, -4)
      ..lineTo(96, -4)
      ..cubicTo(64, -88, -64, -88, -96, -4)
      ..close();
    _shape(c, arch, iron, 1);
    for (var i = 0; i < 15; i++) {
      final x = -88 + i * 12.6;
      final y = -73 * (1 - (x / 101) * (x / 101));
      _line(c, Offset(x, y), Offset(x, y + 5), highlight, 1);
    }
    for (final deck in [(116.0, -119.0), (70.0, -230.0), (25.0, -374.0)]) {
      final w = deck.$1, y = deck.$2;
      _box(c, Rect.fromLTWH(-w, y, w * 2, 8), iron);
      _line(c, Offset(-w - 3, y - 10), Offset(w + 3, y - 10), iron, 2);
      _line(c, Offset(-w - 4, y + 9), Offset(w + 4, y + 9), highlight, 2);
      for (var x = -w; x <= w; x += 7) {
        _line(c, Offset(x, y - 10), Offset(x, y), iron, 1);
        if (w > 30) {
          _line(c, Offset(x, y + 2), Offset(x + 3, y + 6), highlight, .8);
        }
      }
    }
    // Lift shaft / narrow central upper truss and summit observation room.
    _line(c, const Offset(-5, -233), const Offset(-3, -369), iron, 1.5);
    _line(c, const Offset(5, -233), const Offset(3, -369), iron, 1.5);
    for (var i = 0; i < 9; i++) {
      final y = -244 - i * 14.0;
      _line(c, Offset(-19 + i * 1.4, y), Offset(18 - i * 1.4, y - 12), iron, 1);
    }
    _box(c, const Rect.fromLTWH(-13, -398, 26, 18), 0xff8a806b);
    for (var x = -9.0; x < 12; x += 6) {
      _window(c, x, -395, 3, 8);
    }
    _line(c, const Offset(0, -403), const Offset(0, -447), iron, 2.5);
    _line(c, const Offset(-5, -414), const Offset(5, -414), iron, 1);
    _line(c, const Offset(-166, 10), const Offset(166, 10), _stone, 5);
  }

  static void _palaceWing(
    Canvas c,
    double x,
    double width,
    double height,
    FranceTimeOfDay light,
  ) {
    _box(c, Rect.fromLTWH(x, -height, width, height), 0xffc6b99e);
    _box(c, Rect.fromLTWH(x, -height + 7, width, 9), 0xffe9d8b8);
    _shape(
      c,
      _poly([
        Offset(x - 5, -height),
        Offset(x + 12, -height - 30),
        Offset(x + width - 12, -height - 30),
        Offset(x + width + 5, -height),
      ]),
      0xff596c74,
    );
    for (var i = 0; i < width / 13; i++) {
      final xx = x + 8 + i * 13;
      _line(
        c,
        Offset(xx, -height - 25),
        Offset(xx - 8, -height - 3),
        0xff8c9a9c,
        .7,
      );
    }
    final bays = (width / 25).floor();
    for (var i = 0; i < bays; i++) {
      final xx = x + 10 + i * (width - 18) / bays;
      _box(c, Rect.fromLTWH(xx - 4, -height + 20, 3, height - 30), 0xffe0d1b4);
      for (var row = 0; row < 2; row++) {
        final yy = -height + 25 + row * 36;
        _window(c, xx, yy, 11, 22, light.lampsOn && (i + row) % 3 != 0);
        _shape(
          c,
          _poly([
            Offset(xx - 3, yy - 5),
            Offset(xx + 5, yy - 11),
            Offset(xx + 14, yy - 5),
          ]),
          0xffe1d3b8,
          .7,
        );
      }
      final a = Path()
        ..moveTo(xx - 1, -3)
        ..lineTo(xx - 1, -27)
        ..quadraticBezierTo(xx + 6, -39, xx + 13, -27)
        ..lineTo(xx + 13, -3)
        ..close();
      _shape(c, a, light.lampsOn ? 0xffd0ac7a : 0xff696e68, .8);
      _line(c, Offset(xx + 6, -27), Offset(xx + 6, -3), 0xffb1a58f, 1);
      // Roof dormers, chimneys and tiny stone urns give a readable roofline.
      if (i.isEven) {
        _box(c, Rect.fromLTWH(xx, -height - 20, 12, 16), 0xffd8c8a9);
        _shape(
          c,
          _poly([
            Offset(xx - 3, -height - 20),
            Offset(xx + 6, -height - 29),
            Offset(xx + 15, -height - 20),
          ]),
          0xffa4a69c,
          1,
        );
        _window(c, xx + 3, -height - 17, 6, 9, light.lampsOn);
      }
      _line(
        c,
        Offset(xx + 5, -height - 31),
        Offset(xx + 5, -height - 38),
        _stone,
        3,
      );
    }
    for (final y in [-height + 19, -height + 57, -height + 95, -8.0]) {
      _line(c, Offset(x, y), Offset(x + width, y), 0xffe4d5b9, 2);
    }
    for (var row = 0; row < 4; row++) {
      final yy = -height + 31 + row * 27;
      for (var i = 0; i < width / 22; i++) {
        final xx = x + i * 22 + (row.isEven ? 0 : 11);
        _line(c, Offset(xx, yy), Offset(xx + 9, yy), 0x557c7b70, .6);
      }
    }
  }

  static void _louvre(Canvas c, FranceTimeOfDay light) {
    // Compressed Cour Napoleon: richly articulated palace behind glass/pools.
    _shape(
      c,
      _poly(const [
        Offset(-235, -158),
        Offset(-192, -151),
        Offset(-192, 12),
        Offset(-235, 31),
      ]),
      0xffaea68f,
    );
    _palaceWing(c, -230, 185, 158, light);
    _palaceWing(c, 45, 185, 158, light);
    _palaceWing(c, -46, 92, 190, light);
    _shape(
      c,
      _poly(const [
        Offset(-52, -221),
        Offset(-34, -246),
        Offset(34, -246),
        Offset(52, -221),
      ]),
      0xff596d78,
    );
    _box(c, const Rect.fromLTWH(-26, -223, 52, 22), 0xffd6c6a7);
    _shape(
      c,
      _poly(const [Offset(-33, -201), Offset(0, -220), Offset(33, -201)]),
      0xffe2d4b8,
      1,
    );
    _oval(c, const Rect.fromLTWH(-6, -215, 12, 12), 0xff586c70);
    _line(c, const Offset(0, -209), const Offset(0, -213), _paper, .8);
    _line(c, const Offset(0, -209), const Offset(4, -209), _paper, .8);
    _line(c, const Offset(0, -246), const Offset(0, -260), _ink, 1);
    _box(c, const Rect.fromLTWH(-239, 12, 478, 66), 0xffbcb6a4);
    for (var i = 0; i < 11; i++) {
      _line(
        c,
        Offset(-225 + i * 44.0, 78),
        Offset(i * 6.0 - 30, 12),
        0xff9c9b8e,
        .8,
      );
    }
    for (var i = 0; i < 4; i++) {
      _line(
        c,
        Offset(-238, 22 + i * 16.0),
        Offset(238, 22 + i * 16.0),
        0xffd6cdb9,
        1,
      );
    }
    // Invented reflecting pools and two small companion pyramids.
    _shape(
      c,
      _poly(const [
        Offset(-210, 30),
        Offset(-122, 20),
        Offset(-74, 65),
        Offset(-208, 65),
      ]),
      light.lampsOn ? 0xff637c8b : 0xff8ca8a7,
      1,
    );
    for (var i = 0; i < 5; i++) {
      _line(
        c,
        Offset(-197, 37 + i * 5.0),
        Offset(-132 + i * 8, 37 + i * 5.0),
        light.lampsOn ? 0xffc8b48c : 0xffc5d4cb,
        .8,
      );
    }
    for (final x in [-171.0, 177.0]) {
      _shape(
        c,
        _poly([
          Offset(x - 26, 32),
          Offset(x, -1),
          Offset(x + 27, 32),
          Offset(x + 8, 39),
        ]),
        0xffa7beb6,
        1,
      );
      _line(c, Offset(x, -1), Offset(x + 8, 39), _paper, .9);
    }
    const apex = Offset(8, -122),
        left = Offset(-119, 52),
        front = Offset(40, 78),
        right = Offset(145, 42);
    final face = _poly([left, apex, front]);
    final side = _poly([apex, right, front]);
    _shape(c, face, light.lampsOn ? 0xffa6bdc1 : 0xff9abbb9, 1.4);
    _shape(c, side, light.lampsOn ? 0xff92a7b3 : 0xff718f98, 1.4);
    for (final endpoints in [(left, front), (front, right)]) {
      final a = endpoints.$1, b = endpoints.$2;
      for (var i = 1; i < 12; i++) {
        final f = i / 12;
        _line(
          c,
          Offset.lerp(apex, a, f)!,
          Offset.lerp(b, a, f)!,
          0xffe5e0c8,
          .8,
        );
        _line(
          c,
          Offset.lerp(apex, b, f)!,
          Offset.lerp(a, b, f)!,
          0xffdce0cd,
          .8,
        );
      }
    }
    // A few restrained diagonal glass reflections, clipped to their face.
    c.save();
    c.clipPath(face);
    _line(c, const Offset(-90, 64), const Offset(42, -132), 0x55ffffff, 9);
    _line(c, const Offset(-52, 73), const Offset(66, -126), 0x33ffffff, 3);
    c.restore();
    _line(c, left, front, 0xffece1bc, 2);
    _line(c, front, right, 0xffece1bc, 2);
    if (light.lampsOn) {
      _line(c, const Offset(-112, 56), const Offset(38, 81), 0xffffd49b, 2.5);
      _line(c, const Offset(43, 81), const Offset(148, 45), 0xffffd49b, 2.5);
    }
  }

  static void _arc(Canvas c) {
    final arch = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTWH(-125, -257, 250, 257))
      ..moveTo(-51, 0)
      ..lineTo(-51, -125)
      ..cubicTo(-51, -193, 51, -193, 51, -125)
      ..lineTo(51, 0)
      ..close();
    // Shaded return face, attic frieze, masonry joints and receding arch soffit.
    _shape(
      c,
      _poly(const [
        Offset(125, 0),
        Offset(156, -22),
        Offset(156, -269),
        Offset(125, -257),
      ]),
      0xffa99f89,
      1,
    );
    _shape(
      c,
      _poly(const [
        Offset(-125, -257),
        Offset(-99, -279),
        Offset(156, -279),
        Offset(125, -257),
      ]),
      0xffe0d1b3,
      1,
    );
    _shape(c, arch, 0xffccbda0);
    for (var row = 0; row < 15; row++) {
      final y = -13 - row * 16.0;
      for (final sign in [-1.0, 1.0]) {
        final left = sign < 0 ? -123.0 : 55.0;
        _line(c, Offset(left, y), Offset(left + 65, y), 0x558e897a, .65);
        final x = left + (row.isEven ? 23 : 43);
        _line(c, Offset(x, y), Offset(x, y - 15), 0x558e897a, .65);
      }
    }
    for (var i = 0; i < 15; i++) {
      final angle = math.pi + i * math.pi / 14;
      final a = Offset(math.cos(angle) * 51, -125 + math.sin(angle) * 51);
      final b = Offset(math.cos(angle) * 62, -125 + math.sin(angle) * 62);
      _line(c, a, b, 0xffeee0c2, 1.4);
    }
    for (var i = 0; i < 8; i++) {
      _box(c, Rect.fromLTWH(-116 + i * 30.0, -250, 24, 16), 0xffb5aa92);
      _line(
        c,
        Offset(-112 + i * 30.0, -244),
        Offset(-97 + i * 30.0, -244),
        _stone,
        .8,
      );
    }
    _box(c, const Rect.fromLTWH(-136, -280, 272, 25), _stone);
    _box(c, const Rect.fromLTWH(-132, -231, 264, 16), 0xffe0d1b3);
    for (final x in [-110.0, 73.0]) {
      _box(c, Rect.fromLTWH(x, -174, 36, 64), 0xffb2aa90);
      // Abstract relief marks avoid copying the monument's sculptural groups.
      _line(c, Offset(x + 8, -156), Offset(x + 25, -119), _stone, 5);
      _line(c, Offset(x + 26, -158), Offset(x + 8, -120), _stone, 4);
    }
    for (var i = 0; i < 13; i++) {
      _line(
        c,
        Offset(-118 + i * 19, -274),
        Offset(-118 + i * 19, -263),
        _ink,
        1,
      );
    }
    _line(c, const Offset(-154, 6), const Offset(155, 6), _stone, 7);
  }

  static void _chateau(Canvas c, FranceTimeOfDay light) {
    _box(c, const Rect.fromLTWH(-139, -134, 279, 134), 0xffd8ceb4);
    _shape(
      c,
      _poly(const [
        Offset(-151, -134),
        Offset(-117, -196),
        Offset(116, -196),
        Offset(152, -134),
      ]),
      0xff64787c,
    );
    for (final x in [-152.0, 122.0]) {
      _box(c, Rect.fromLTWH(x, -180, 41, 180), _stone);
      _shape(
        c,
        _poly([
          Offset(x - 9, -180),
          Offset(x + 20, -253),
          Offset(x + 50, -180),
        ]),
        0xff64787c,
      );
      for (var i = 0; i < 3; i++) {
        _window(c, x + 13, -158 + i * 50, 14, 27, light.lampsOn);
      }
    }
    for (var i = 0; i < 5; i++) {
      final x = -106 + i * 48.0;
      _window(c, x, -109, 20, 37, light.lampsOn);
      _window(c, x, -58, 20, 36, light.lampsOn);
      _box(c, Rect.fromLTWH(x, -172, 21, 34), _stone);
      _shape(
        c,
        _poly([
          Offset(x - 4, -172),
          Offset(x + 10, -194),
          Offset(x + 25, -172),
        ]),
        0xff64787c,
      );
    }
    _shape(
      c,
      Path()
        ..moveTo(-14, 0)
        ..lineTo(-14, -38)
        ..quadraticBezierTo(0, -56, 16, -38)
        ..lineTo(16, 0)
        ..close(),
      0xff6b7b6e,
    );
    for (var row = 0; row < 5; row++) {
      final yy = -143.0 - row * 10.0, half = 144 - row * 5.0;
      _line(c, Offset(-half, yy), Offset(half, yy), 0xff91a0a0, .8);
      for (var i = 0; i < 12; i++) {
        final x = -125.0 + i * 22 + (row.isEven ? 0 : 8);
        _line(c, Offset(x, yy), Offset(x + 4, yy - 8), 0xff869898, .7);
      }
    }
    for (final y in [-120.0, -68.0, -14.0]) {
      _line(c, Offset(-138, y), Offset(140, y), 0xffe9dfc8, 3);
    }
    for (var i = 0; i < 7; i++) {
      final x = -135 + i * 42.0;
      _line(c, Offset(x, -126), Offset(x, -4), 0xffb2aa95, .7);
    }
    _line(c, const Offset(0, -36), const Offset(0, -2), 0xffb9b29b, 1);
    _box(c, const Rect.fromLTWH(-22, 0, 47, 5), 0xffb7b19b);
    for (final x in [-85.0, 84.0]) {
      _box(c, Rect.fromLTWH(x, -216, 12, 44), _stone);
    }
    _line(c, const Offset(-180, 9), const Offset(184, 9), 0xffa5aa8b, 8);
  }

  static void _house(
    Canvas c,
    double x,
    double y,
    double scale, [
    bool lit = false,
  ]) {
    c.save();
    c.translate(x, y);
    c.scale(scale);
    _box(c, const Rect.fromLTWH(-55, -86, 110, 86), 0xffd2ba92);
    _shape(
      c,
      _poly(const [Offset(-64, -86), Offset(0, -128), Offset(64, -86)]),
      _roof,
    );
    _window(c, -36, -65, 20, 25, lit);
    _window(c, 16, -65, 20, 25, lit);
    _box(c, const Rect.fromLTWH(-12, -34, 24, 34), _pine);
    for (var row = 0; row < 4; row++) {
      final yy = -94 - row * 8.0, half = 53 - row * 13.0;
      _line(c, Offset(-half, yy), Offset(half, yy), 0xffb39170, .8);
    }
    for (final x in [-36.0, 16.0]) {
      for (final side in [-7.0, 23.0]) {
        _box(c, Rect.fromLTWH(x + side, -66, 5, 27), 0xff8a9a8b);
        for (var i = 0; i < 5; i++) {
          _line(
            c,
            Offset(x + side, -62 + i * 5.0),
            Offset(x + side + 5, -62 + i * 5.0),
            0xff596e65,
            .6,
          );
        }
      }
    }
    _line(c, const Offset(-60, 3), const Offset(60, 3), _stone, 4);
    for (var i = 0; i < 7; i++) {
      _line(
        c,
        Offset(-51 + i * 15.0, -7),
        Offset(-43 + i * 15.0, -7),
        0xffb9a98b,
        .8,
      );
    }

    c.restore();
  }

  static void _market(Canvas c, FranceTimeOfDay light) {
    _house(c, -106, -12, .95, light.lampsOn);
    _house(c, 86, -7, 1.1, light.lampsOn);
    _box(c, const Rect.fromLTWH(-157, -18, 302, 18), 0xffa4aa8d);
    for (final x in [-133.0, 130.0]) {
      _line(c, Offset(x, 0), Offset(x, -138), _ink, 4);
    }
    _shape(
      c,
      _poly(const [
        Offset(-151, -130),
        Offset(145, -130),
        Offset(160, -94),
        Offset(-165, -94),
      ]),
      _paper,
    );
    for (var i = 0; i < 8; i++) {
      final x = -144 + i * 37.0;
      _shape(
        c,
        _poly([
          Offset(x, -130),
          Offset(x + 17, -130),
          Offset(x + 21, -94),
          Offset(x - 4, -94),
        ]),
        i.isEven ? _red : _lavender,
        1,
      );
    }
    _box(c, const Rect.fromLTWH(-154, -55, 304, 16), _stone);
    for (var i = 0; i < 7; i++) {
      _bunch(c, Offset(-123 + i * 40, -64), i.isEven ? _pine : 0xffb98a53);
    }
    _basketShape(c, const Offset(35, -61), .65);
  }

  static void _vineyard(Canvas c) {
    _house(c, 0, -94, .9);
    for (var row = 0; row < 3; row++) {
      final y = -77 + row * 37.0;
      for (var i = 0; i < 6; i++) {
        final x = -176 + i * 66.0;
        _line(c, Offset(x, y + 30), Offset(x, y - 24), _ink, 2);
        _line(c, Offset(x - 23, y), Offset(x + 33, y), _pine, 6);
        _bunch(c, Offset(x + 4, y + 11), 0xff7a698d);
        for (final dx in [-17.0, 13.0]) {
          _shape(
            c,
            _poly([
              Offset(x + dx, y),
              Offset(x + dx - 7, y - 10),
              Offset(x + dx + 2, y - 14),
              Offset(x + dx + 10, y - 7),
            ]),
            0xff748568,
            .6,
          );
          _line(
            c,
            Offset(x + dx, y),
            Offset(x + dx + 2, y - 10),
            0xffa3ae85,
            .7,
          );
        }
        _line(
          c,
          Offset(x - 19, y + 26),
          Offset(x + 25, y + 26),
          0xff969778,
          .7,
        );
      }
    }
    _line(c, const Offset(-199, 40), const Offset(200, 40), _stone, 7);
    _atLocal(c, const Offset(-154, 47), .55, (c) => _person(c, _pine));
    _atLocal(c, const Offset(150, 47), .55, (c) => _person(c, _red));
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

  static void _festivalSquare(Canvas c, FranceTimeOfDay light) {
    _house(c, -111, -17, .95, light.lampsOn);
    _house(c, 54, -8, 1.15, light.lampsOn);
    _line(c, const Offset(-195, 12), const Offset(195, 12), _stone, 9);
    _line(c, const Offset(-186, -181), const Offset(182, -181), _ink, 1);
    for (var i = 0; i < 9; i++) {
      final x = -178 + i * 42.0;
      _shape(
        c,
        _poly([Offset(x, -181), Offset(x + 22, -181), Offset(x + 11, -160)]),
        i.isEven ? _lavender : _gold,
        1,
      );
    }
  }

  static void _bunch(Canvas c, Offset at, int color) {
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3 - i; j++) {
        c.drawCircle(
          at + Offset(j * 6 + i * 3, i * 6.0),
          4,
          Paint()..color = Color(color),
        );
      }
    }
    _line(c, at + const Offset(7, -3), at + const Offset(10, -10), _pine, 2);
  }

  static void _basketShape(Canvas c, Offset at, double scale) {
    _atLocal(c, at, scale, _drawBasket);
  }

  static void _drawBasket(Canvas c) {
    _line(c, const Offset(-20, 11), const Offset(-16, -5), 0xff92734c, 3);
    _line(c, const Offset(-16, -5), const Offset(0, -13), 0xff92734c, 3);
    _line(c, const Offset(0, -13), const Offset(17, -5), 0xff92734c, 3);
    _line(c, const Offset(17, -5), const Offset(21, 11), 0xff92734c, 3);
    _bunch(c, const Offset(-13, 3), 0xff817196);
    _oval(c, const Rect.fromLTWH(2, -1, 22, 10), 0xffd2b077);
    _shape(
      c,
      _poly(const [
        Offset(-24, 10),
        Offset(25, 10),
        Offset(19, 34),
        Offset(-18, 34),
      ]),
      0xffbd9a65,
      1,
    );
    for (var i = 0; i < 5; i++) {
      _line(c, Offset(-18 + i * 9, 13), Offset(-14 + i * 7, 31), 0xff8c7657, 1);
    }
    for (var i = 0; i < 3; i++) {
      _line(
        c,
        Offset(-21 + i * 2, 16 + i * 7),
        Offset(23 - i * 2, 16 + i * 7),
        0xffe1c49b,
        1,
      );
    }
  }

  static void _drawCart(Canvas c) {
    _shape(
      c,
      _poly(const [
        Offset(-101, -44),
        Offset(99, -44),
        Offset(86, 5),
        Offset(-85, 5),
      ]),
      0xffa58d67,
    );
    for (var i = 0; i < 7; i++) {
      _line(c, Offset(-87 + i * 28, -40), Offset(-75 + i * 24, 2), _stone, 2);
    }
    for (var i = 0; i < 6; i++) {
      _bunch(c, Offset(-82 + i * 28, -56), 0xff7b6990);
    }
    for (final x in [-67.0, 65.0]) {
      _oval(c, Rect.fromCircle(center: Offset(x, 18), radius: 25), _ink);
      _oval(c, Rect.fromCircle(center: Offset(x, 18), radius: 21), 0xff87785c);
    }
    _line(c, const Offset(93, -10), const Offset(130, -30), _ink, 4);
  }

  // Invented contemporary courtyard duo, not a regional folk-costume claim.
  static void _guitarist(Canvas c) {
    _person(c, _red);
    _oval(c, const Rect.fromLTWH(-26, -76, 35, 44), _roof);
    _oval(c, const Rect.fromLTWH(-20, -86, 27, 30), _roof);
    _line(c, const Offset(-6, -68), const Offset(34, -103), _stone, 7);
    _oval(c, const Rect.fromLTWH(-12, -66, 10, 12), _ink);
    _line(c, const Offset(-24, -77), const Offset(-1, -56), 0xffc99e7f, 6);
    _line(c, const Offset(23, -83), const Offset(22, -93), 0xffc99e7f, 6);
  }

  static void _violinist(Canvas c) {
    _person(c, _pine);
    _oval(c, const Rect.fromLTWH(-25, -100, 25, 16), _roof);
    _oval(c, const Rect.fromLTWH(-8, -99, 22, 14), _roof);
    _line(c, const Offset(-19, -93), const Offset(-44, -80), _stone, 5);
    _line(c, const Offset(-24, -78), const Offset(-36, -85), 0xffc99e7f, 6);
    _line(c, const Offset(23, -80), const Offset(9, -94), 0xffc99e7f, 6);
    _line(c, const Offset(-20, -113), const Offset(14, -77), _ink, 2);
  }

  static void _tambourinaire(Canvas c) {
    // One musician plays the small pipe with the left hand and suspended drum
    // with the right. Ordinary modern clothing; no invented historic uniform.
    _person(c, _paper);
    _line(c, const Offset(-12, -102), const Offset(-32, -64), _roof, 5);
    _line(c, const Offset(-20, -79), const Offset(-26, -80), 0xffc99e7f, 6);
    _line(c, const Offset(20, -86), const Offset(38, -41), _ink, 2);
    _box(c, const Rect.fromLTWH(29, -55, 38, 70), _stone);
    _oval(c, const Rect.fromLTWH(29, -64, 38, 16), _paper);
    for (var i = 0; i < 4; i++) {
      _line(c, Offset(32 + i * 10, -49), Offset(32 + i * 10, 12), _red, 1);
    }
    _line(c, const Offset(30, 14), const Offset(66, 14), _ink, 2);
  }

  static void _foodTable(Canvas c) {
    _box(c, const Rect.fromLTWH(-73, -48, 147, 10), _stone);
    for (final x in [-62.0, 59.0]) {
      _line(c, Offset(x, -38), Offset(x, 35), 0xff897554, 7);
    }
    _oval(c, const Rect.fromLTWH(-55, -61, 47, 14), 0xffd4b377);
    _bunch(c, const Offset(15, -60), _pine);
    _basketShape(c, const Offset(47, -65), .6);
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

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    host.dispose();
    for (final p in _scenery.values) {
      p.dispose();
    }
    _scenery.clear();
    _basket.dispose();
    _cart.dispose();
  }
}
