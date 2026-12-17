import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../application/christmas_location_theme.dart';
import '../application/christmas_theme.dart';
import '../application/scene_contract.dart';
import 'host_rig.dart';
import '../application/britain_theme.dart';
import 'britain_artwork.dart';
import '../application/estonia_theme.dart';
import 'estonia_artwork.dart';
import '../application/denmark_theme.dart';
import 'denmark_artwork.dart';
import '../application/france_theme.dart';
import 'france_artwork.dart';
import '../application/germany_theme.dart';
import 'germany_artwork.dart';

typedef _DrawBase = void Function(
  Canvas,
  Size,
  SceneRole,
  double,
  double,
  ChristmasTimeOfDay,
);

final class _BaseArtwork {
  _BaseArtwork(
    this.host,
    this.prepare,
    this.draw,
    this.pictures,
    this.bytes,
    this.dispose,
  );
  final HostArtwork host;
  final Future<void> Function() prepare;
  final _DrawBase draw;
  final int Function() pictures, bytes;
  final void Function() dispose;
}

/// One base owns the only rig. An overlay never instantiates/draws a second host.
final class ChristmasLocationArtwork {
  ChristmasLocationArtwork(this.preset) : _base = _createBase(preset);
  final ChristmasLocationPreset preset;
  final _BaseArtwork _base;
  ui.Picture? _overlay;
  Size? _size;
  ChristmasTimeOfDay? _lighting;
  bool _disposed = false;
  int overlayBuilds = 0;
  HostArtwork get host => _base.host;
  int get pictureCount =>
      _disposed ? 0 : _base.pictures() + (_overlay == null ? 0 : 1);
  int get overlayPictureCount => _overlay == null ? 0 : 1;
  int get approximatePictureBytes =>
      _disposed ? 0 : _base.bytes() + (_overlay?.approximateBytesUsed ?? 0);
  Future<void> prepare() => _base.prepare();
  void paint(
    Canvas c,
    Size size,
    SceneRole role,
    double seconds, {
    double? ambientSeconds,
    ChristmasTimeOfDay timeOfDay = ChristmasTimeOfDay.earlyEvening,
  }) {
    if (_disposed) throw StateError('disposed Christmas/location artwork');
    if (size.isEmpty) return;
    final errors = christmasLocationCompatibility(preset, size);
    if (errors.isNotEmpty) throw ArgumentError(errors.join(', '));
    final world = role == SceneRole.poster ? 0.0 : ambientSeconds ?? seconds;
    _base.draw(c, size, role, seconds, world, timeOfDay);
    paintOverlay(c, size, world, timeOfDay: timeOfDay);
  }

  /// Public for composition review: transparent props/effects only, never a rig.
  void paintOverlay(
    Canvas c,
    Size size,
    double seconds, {
    ChristmasTimeOfDay timeOfDay = ChristmasTimeOfDay.earlyEvening,
  }) {
    if (_disposed) throw StateError('disposed Christmas/location artwork');
    if (!seconds.isFinite || seconds < 0) {
      throw ArgumentError.value(seconds, 'seconds');
    }
    if (size.isEmpty) return;
    if (_size != size || _lighting != timeOfDay) {
      _overlay?.dispose();
      _overlay = null;
      final rec = ui.PictureRecorder();
      _drawStatic(Canvas(rec), size, timeOfDay);
      _overlay = rec.endRecording();
      _size = size;
      _lighting = timeOfDay;
      overlayBuilds++;
    }
    c.save();
    c.clipRect(Offset.zero & size);
    c.drawPicture(_overlay!);
    if (timeOfDay.lampsOn &&
        (preset == ChristmasLocationPreset.london ||
            preset == ChristmasLocationPreset.copenhagen)) {
      final gold = Color(christmasLocationContent[preset]!.palette['gold']!);
      final phase = (christmasLocationContent[preset]!.seeds.overlay % 17) / 17;
      for (var i = 0; i < 12; i++) {
        final x = size.width * (.045 + i * .039),
            y = size.height * (.785 + (i % 3) * .022);
        final opacity =
            .14 + .04 * math.sin(2 * math.pi * (seconds % 60) / 6 + i + phase);
        for (var row = 0; row < 3; row++) {
          c.drawLine(
            Offset(x - row * 1.5, y + row * 3),
            Offset(x + size.width * (.015 + row * .003), y + row * 3),
            Paint()
              ..color = gold.withValues(alpha: opacity / (row + 1))
              ..strokeWidth = 1.5,
          );
        }
      }
    }
    c.restore();
  }

  void _drawStatic(Canvas c, Size s, ChristmasTimeOfDay light) {
    final palette = christmasLocationContent[preset]!.palette;
    final ink = Color(palette['ink']!),
        paper = Color(palette['paper']!),
        red = Color(palette['red']!),
        gold = Color(palette['gold']!);
    final pine = Color.lerp(
      const Color(ChristmasColors.pine),
      light.skyTop,
      light.isNight ? .25 : .05,
    )!;
    final box = preset.treeRegion.inViewport(s);
    final unit = math.min(box.width / 190, box.height / 320);
    c.save();
    c.translate(box.center.dx, s.height * .86);
    c.scale(unit);
    // Low timber display deck sits above the riverbank/paving, never in the sky.
    _shape(
      c,
      Path()..addRect(const Rect.fromLTWH(-94, -5, 188, 23)),
      Color.lerp(paper, ink, .18)!,
      ink,
    );
    _shape(
      c,
      Path()..addRect(const Rect.fromLTWH(-10, -31, 20, 28)),
      const Color(0xff866953),
      ink,
    );
    for (var tier = 3; tier >= 0; tier--) {
      final y = -275 + tier * 54.0, w = 30 + tier * 17.0;
      final path = Path()
        ..moveTo(0, y)
        ..cubicTo(-w * .27, y + 23, -w * .53, y + 49, -w - 7, y + 76)
        ..quadraticBezierTo(-w * .5, y + 83, -w * .26, y + 72)
        ..quadraticBezierTo(0, y + 88, w * .42, y + 74)
        ..quadraticBezierTo(w * .8, y + 84, w + 8, y + 76)
        ..cubicTo(w * .6, y + 45, w * .22, y + 22, 0, y)
        ..close();
      _shape(c, path, Color.lerp(pine, paper, tier.isOdd ? .07 : 0)!, ink);
      c.save();
      c.clipPath(path);
      for (var row = 0; row < 8; row++) {
        final yy = y + 20 + row * 8, half = w * (row + 2) / 10;
        for (final sign in [-1.0, 1.0]) {
          _line(
            c,
            Offset(sign * 2, yy - 7),
            Offset(sign * half, yy + 7),
            const Color(0x887fac85),
            1.2,
          );
          for (var j = 1; j < 5; j++) {
            final x = sign * half * j / 5;
            _line(
              c,
              Offset(x, yy + j * 2),
              Offset(x + sign * 5, yy + j * 2 + 4),
              const Color(0x667fac85),
              .7,
            );
          }
        }
      }
      c.restore();
      c.drawPath(
        Path()
          ..moveTo(-w * .75, y + 50)
          ..quadraticBezierTo(0, y + 79, w * .82, y + 58),
        Paint()
          ..color = gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      for (var j = 0; j < 5; j++) {
        final at = Offset(-w * .65 + j * w * .32, y + 54 + (j % 2) * 10);
        _line(c, at - const Offset(0, 5), at, gold, .7);
        c.drawCircle(at, 3.8, Paint()..color = j.isEven ? red : gold);
        c.drawCircle(at - const Offset(1, 1.3), 1, Paint()..color = paper);
        if (light.lampsOn) _glow(c, at, gold, 9);
      }
    }
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5, r = i.isEven ? 15.0 : 6.5;
      if (i == 0) {
        star.moveTo(math.cos(a) * r, -283 + math.sin(a) * r);
      } else {
        star.lineTo(math.cos(a) * r, -283 + math.sin(a) * r);
      }
    }
    star.close();
    _shape(c, star, gold, ink);
    if (light.lampsOn) _glow(c, const Offset(0, -283), gold, 25);
    for (var i = 0; i < 3; i++) {
      final x = -79 + i * 57.0, y = -27 - (i % 2) * 13.0;
      _shape(
        c,
        Path()..addRect(Rect.fromLTWH(x, y, 45, 33)),
        i.isEven ? red : pine,
        ink,
      );
      _line(c, Offset(x + 22, y), Offset(x + 22, y + 33), gold, 3);
      _line(c, Offset(x, y + 13), Offset(x + 45, y + 13), gold, 3);
      for (final sign in [-1.0, 1.0]) {
        c.drawOval(
          Rect.fromCenter(
            center: Offset(x + 22 + sign * 6, y - 3),
            width: 15,
            height: 8,
          ),
          Paint()
            ..color = gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7,
        );
      }
    }
    c.restore();
    // Festoon poles and curve are entirely below the central quiet reservation.
    final topY = math.max(s.height * .565, s.height * .86 - 320 * unit);
    final drop = unit * 55;
    final left = Offset(s.width * (.47 + preset.decorationOffset), topY),
        right = Offset(s.width * (.675 + preset.decorationOffset), topY);
    for (final at in [left, right]) {
      _line(c, at, Offset(at.dx, s.height * .86), ink, 1.4);
    }
    c.drawPath(
      Path()
        ..moveTo(left.dx, left.dy)
        ..quadraticBezierTo(
          s.width * (.58 + preset.decorationOffset),
          topY + drop,
          right.dx,
          right.dy,
        ),
      Paint()
        ..color = pine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < 13; i++) {
      final p = i / 12;
      final at = Offset(
        left.dx + (right.dx - left.dx) * p,
        topY + 2 * drop * p * (1 - p),
      );
      _line(c, at, at + const Offset(0, 4), ink, .7);
      c.drawCircle(
        at + const Offset(0, 5),
        2,
        Paint()..color = i.isEven ? gold : red,
      );
      if (light.lampsOn) _glow(c, at + const Offset(0, 5), gold, 8);
    }
  }

  static void _line(Canvas c, Offset a, Offset b, Color color, double width) =>
      c.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
  static void _shape(Canvas c, Path p, Color fill, Color ink) {
    c.drawPath(p, Paint()..color = fill);
    c.drawPath(
      p,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  static void _glow(Canvas c, Offset at, Color color, double radius) {
    c.drawCircle(
      at,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(at, radius, [
          color.withValues(alpha: .25),
          color.withValues(alpha: 0),
        ]),
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _overlay?.dispose();
    _overlay = null;
    _base.dispose();
  }

  static _BaseArtwork _createBase(ChristmasLocationPreset preset) {
    switch (preset) {
      case ChristmasLocationPreset.london:
        final art = BritainArtwork();
        return _BaseArtwork(
          art.host,
          art.prepare,
          (c, s, role, t, world, light) => art.paint(
            c,
            s,
            BritainPreset.towerBridge,
            role,
            t,
            ambientSeconds: world,
            timeOfDay: switch (light) {
              ChristmasTimeOfDay.daylight => BritainTimeOfDay.daylight,
              ChristmasTimeOfDay.sunset => BritainTimeOfDay.sunset,
              ChristmasTimeOfDay.earlyEvening => BritainTimeOfDay.earlyEvening,
              ChristmasTimeOfDay.lateEvening => BritainTimeOfDay.lateEvening,
            },
          ),
          () => art.pictureCount,
          () => art.approximatePictureBytes,
          art.dispose,
        );
      case ChristmasLocationPreset.tallinn:
        final art = EstoniaArtwork();
        return _BaseArtwork(
          art.host,
          art.prepare,
          (c, s, role, t, world, light) => art.paint(
            c,
            s,
            EstoniaPreset.oldTown,
            role,
            t,
            ambientSeconds: world,
            timeOfDay: switch (light) {
              ChristmasTimeOfDay.daylight => EstoniaTimeOfDay.daylight,
              ChristmasTimeOfDay.sunset => EstoniaTimeOfDay.sunset,
              ChristmasTimeOfDay.earlyEvening => EstoniaTimeOfDay.earlyEvening,
              ChristmasTimeOfDay.lateEvening => EstoniaTimeOfDay.lateEvening,
            },
          ),
          () => art.pictureCount,
          () => art.approximatePictureBytes,
          art.dispose,
        );
      case ChristmasLocationPreset.copenhagen:
        final art = DenmarkArtwork();
        return _BaseArtwork(
          art.host,
          art.prepare,
          (c, s, role, t, world, light) => art.paint(
            c,
            s,
            DenmarkPreset.nyhavn,
            role,
            t,
            ambientSeconds: world,
            timeOfDay: switch (light) {
              ChristmasTimeOfDay.daylight => DenmarkTimeOfDay.daylight,
              ChristmasTimeOfDay.sunset => DenmarkTimeOfDay.sunset,
              ChristmasTimeOfDay.earlyEvening => DenmarkTimeOfDay.earlyEvening,
              ChristmasTimeOfDay.lateEvening => DenmarkTimeOfDay.lateEvening,
            },
          ),
          () => art.pictureCount,
          () => art.approximatePictureBytes,
          art.dispose,
        );
      case ChristmasLocationPreset.france:
        final art = FranceArtwork();
        return _BaseArtwork(
          art.host,
          art.prepare,
          (c, s, role, t, world, light) => art.paint(
            c,
            s,
            FrancePreset.loire,
            role,
            t,
            ambientSeconds: world,
            timeOfDay: switch (light) {
              ChristmasTimeOfDay.daylight => FranceTimeOfDay.daylight,
              ChristmasTimeOfDay.sunset => FranceTimeOfDay.sunset,
              ChristmasTimeOfDay.earlyEvening => FranceTimeOfDay.earlyEvening,
              ChristmasTimeOfDay.lateEvening => FranceTimeOfDay.lateEvening,
            },
          ),
          () => art.pictureCount,
          () => art.approximatePictureBytes,
          art.dispose,
        );
      case ChristmasLocationPreset.germany:
        final art = GermanyArtwork();
        return _BaseArtwork(
          art.host,
          art.prepare,
          (c, s, role, t, world, light) => art.paint(
            c,
            s,
            GermanyPreset.munich,
            role,
            t,
            ambientSeconds: world,
            timeOfDay: switch (light) {
              ChristmasTimeOfDay.daylight => GermanyTimeOfDay.daylight,
              ChristmasTimeOfDay.sunset => GermanyTimeOfDay.sunset,
              ChristmasTimeOfDay.earlyEvening => GermanyTimeOfDay.earlyEvening,
              ChristmasTimeOfDay.lateEvening => GermanyTimeOfDay.lateEvening,
            },
          ),
          () => art.pictureCount,
          () => art.approximatePictureBytes,
          art.dispose,
        );
    }
  }
}
