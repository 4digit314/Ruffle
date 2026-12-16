import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../application/winter_theme.dart';
import '../application/winter_clock.dart';
import '../application/winter_scene_contract.dart';
import 'host_rig.dart';

/// Flutter scenery/host + one bounded Compose snow layer on Android.
/// Flutter snow is the shared-platform and native-error fallback.
class WinterScene extends StatefulWidget {
  const WinterScene({
    this.preset = WinterPreset.evening,
    this.paused = false,
    this.reducedMotion = false,
    this.celebration = 0,
    super.key,
  });
  final WinterPreset preset;
  final bool paused, reducedMotion;
  final int celebration;
  @override
  State<WinterScene> createState() => _WinterSceneState();
}

class _WinterSceneState extends State<WinterScene> with WidgetsBindingObserver {
  late final WinterClock time;
  late HostArtwork artwork;
  late List<WinterFlake> snow;
  MethodChannel? native;
  bool nativeReady = false, nativeFailed = false, running = false;
  bool foreground = true;
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    time = WinterClock();
    artwork = HostArtwork(winterScenePreset(widget.preset).skin);
    prepareArtwork(artwork);
    snow = winterSnow(widget.preset);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(WinterScene old) {
    super.didUpdateWidget(old);
    if (old.preset != widget.preset) {
      snow = winterSnow(widget.preset);
      time.reset();
      artwork.dispose();
      artwork = HostArtwork(winterScenePreset(widget.preset).skin);
      prepareArtwork(artwork);
      nativeReady = false;
      nativeFailed = false;
      native = null;
    }
    if (old.celebration != widget.celebration) time.celebrate();
    sync();
  }

  void prepareArtwork(HostArtwork target) {
    unawaited(
      target.prepare().then((_) {
        if (mounted && identical(artwork, target)) setState(() {});
      }),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    sync();
  }

  void sync() {
    final active =
        foreground &&
        !widget.paused &&
        !widget.reducedMotion &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    final changed = active != running;
    running = active;
    // The host and fallback share one bounded 30-step timer. Scenery and
    // authored body-part pictures are cached and do not rebuild each frame.
    if (active) {
      if (!time.isAnimating) time.repeat();
    } else {
      time.stop();
    }
    if (changed) unawaited(controlNative());
  }

  Future<void> controlNative() async {
    final channel = native;
    if (channel == null) return;
    try {
      await channel
          .invokeMethod<void>('running', running)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      if (!mounted || native != channel) return;
      setState(() {
        nativeFailed = true;
        nativeReady = false;
        native = null;
      });
      sync();
    }
  }

  Future<void> created(int id) async {
    final channel = MethodChannel('ruffle/winter/$id');
    native = channel;
    try {
      await channel
          .invokeMethod<void>('running', running)
          .timeout(const Duration(seconds: 2));
      if (mounted && native == channel) {
        setState(() => nativeReady = true);
        sync();
      }
    } catch (_) {
      if (mounted && native == channel) {
        setState(() {
          nativeFailed = true;
          nativeReady = false;
          native = null;
        });
        sync();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    time.dispose();
    artwork.dispose();
    // PlatformView disposal owns its composition/channel and stops native work.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final static =
        widget.reducedMotion || MediaQuery.disableAnimationsOf(context);
    final compose = android && !nativeFailed && !static;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: IgnorePointer(
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: WinterSceneryPainter(widget.preset),
                    ),
                  ),
                  if (!compose || !nativeReady)
                    CustomPaint(
                      painter: WinterSnowPainter(snow, time, static: static),
                    ),
                  if (compose)
                    AndroidView(
                      key: ValueKey(widget.preset),
                      viewType: 'ruffle/winter',
                      creationParamsCodec: const StandardMessageCodec(),
                      creationParams: {
                        'snow': [
                          for (final p in snow) [p.x, p.y, p.radius, p.turns],
                        ],
                      },
                      onPlatformViewCreated: (id) => unawaited(created(id)),
                    ),
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: WinterHostPainter(
                        artwork,
                        time,
                        widget.preset.seed,
                        static: static,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!static)
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ValueListenableBuilder<bool>(
                  valueListenable: time.introVisible,
                  builder: (context, visible, child) => visible
                      ? TextButton(
                          onPressed: time.skipIntro,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: const Color(0x55202c39),
                          ),
                          child: const Text('Skip intro'),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class WinterSnowPainter extends CustomPainter {
  WinterSnowPainter(this.snow, this.time, {this.static = false})
    : super(repaint: time);
  final List<WinterFlake> snow;
  final ValueListenable<double> time;
  final bool static;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xcceff7ff);
    for (final flake in snow) {
      final p = flake.position(static ? 0 : (time.value * 1800).floor() / 30);
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        flake.radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(WinterSnowPainter old) =>
      old.snow != snow || old.static != static;
}

class WinterSceneryPainter extends CustomPainter {
  const WinterSceneryPainter(this.preset);
  final WinterPreset preset;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Color(preset.sky));
    final scale = winterGeometry.coverScale(size);
    canvas.save();
    canvas.translate(
      (size.width - winterGeometry.artworkSize.width * scale) *
          winterGeometry.camera.x,
      (size.height - winterGeometry.artworkSize.height * scale) *
          winterGeometry.camera.y,
    );
    canvas.scale(scale);
    final ink = Paint()
      ..color = const Color(WinterColors.ink)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    void shape(List<Offset> points, int color) {
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(path, Paint()..color = Color(color));
      canvas.drawPath(path, ink);
      canvas.save();
      canvas.translate(1.3, .7);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x40263c50)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.restore();
    }

    canvas.drawCircle(
      const Offset(1510, 170),
      62,
      Paint()..color = const Color(0xffeadfc6),
    );
    shape(const [
      Offset(-100, 800),
      Offset(300, 235),
      Offset(600, 660),
      Offset(960, 270),
      Offset(1340, 730),
      Offset(1630, 320),
      Offset(2040, 800),
    ], WinterColors.wash);
    shape(const [
      Offset(172, 420),
      Offset(300, 235),
      Offset(438, 430),
      Offset(308, 383),
    ], 0xffe6edf0);
    shape(const [
      Offset(820, 460),
      Offset(960, 270),
      Offset(1105, 463),
      Offset(950, 410),
    ], 0xffedf2f2);
    final ground = Path()
      ..moveTo(0, 770)
      ..quadraticBezierTo(480, 680, 960, 800)
      ..quadraticBezierTo(1490, 680, 1920, 760)
      ..lineTo(1920, 1080)
      ..lineTo(0, 1080)
      ..close();
    canvas.drawPath(ground, Paint()..color = const Color(WinterColors.snow));
    for (final x in [80.0, 240.0, 430.0, 1510.0, 1720.0, 1860.0]) {
      shape([
        Offset(x - 12, 870),
        Offset(x + 12, 870),
        Offset(x + 12, 660),
        Offset(x - 12, 660),
      ], 0xff6a5a52);
      for (var layer = 0; layer < 3; layer++) {
        final y = 500.0 + layer * 85;
        shape([
          Offset(x, y),
          Offset(x - 85 - layer * 18, y + 165),
          Offset(x + 85 + layer * 18, y + 165),
        ], 0xff355c61);
        canvas.drawLine(
          Offset(x, y),
          Offset(x - 85 - layer * 18, y + 165),
          Paint()
            ..color = const Color(0xffe9f0ee)
            ..strokeWidth = 9,
        );
      }
    }
    shape(const [
      Offset(610, 815),
      Offset(610, 650),
      Offset(840, 650),
      Offset(840, 815),
    ], 0xff8a6253);
    shape(const [
      Offset(565, 660),
      Offset(722, 525),
      Offset(885, 660),
    ], 0xffeaf0ef);
    canvas.drawRect(
      const Rect.fromLTWH(695, 720, 55, 95),
      Paint()..color = const Color(0xff3d4149),
    );
    for (final x in [635.0, 775.0]) {
      canvas.drawRect(
        Rect.fromLTWH(x, 700, 38, 45),
        Paint()..color = const Color(WinterColors.light),
      );
      canvas.drawLine(Offset(x + 19, 700), Offset(x + 19, 745), ink);
    }
    for (var i = 0; i < 12; i++) {
      canvas.drawCircle(
        Offset(605 + i * 22, 669 + math.sin(i / 11 * math.pi) * 15),
        4,
        Paint()..color = const Color(0xfff8d69c),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(WinterSceneryPainter old) => old.preset != preset;
}

class WinterHostPainter extends CustomPainter {
  WinterHostPainter(
    this.artwork,
    this.time,
    this.variation, {
    required this.static,
  }) : super(repaint: time);
  final HostArtwork artwork;
  final WinterClock time;
  final int variation;
  final bool static;
  @override
  void paint(Canvas canvas, Size size) {
    paintWinterHostFrame(
      canvas,
      size,
      artwork,
      seconds: time.seconds,
      variation: variation,
      static: static,
      celebrationProgress: time.celebrationProgress,
      introProgress: time.introVisible.value ? time.introProgress : null,
    );
  }

  @override
  bool shouldRepaint(WinterHostPainter old) =>
      old.artwork != artwork ||
      old.time != time ||
      old.static != static ||
      old.variation != variation;
}

/// Same host, staging and celebration strokes in runtime and offline previews.
void paintWinterHostFrame(
  Canvas canvas,
  Size size,
  HostArtwork artwork, {
  required double seconds,
  required int variation,
  bool static = false,
  double? introProgress,
  double? celebrationProgress,
}) {
  final frozen = static || artwork.cacheFailed;
  final celebration = frozen ? null : celebrationProgress;
  final pose = winterScenePose(
    seconds: seconds,
    visualSeed: variation,
    poster: frozen,
    celebrationProgress: celebration,
    introProgress: introProgress,
  );
  paintHost(canvas, size, artwork, pose);
  if (celebration != null) {
    final paint = Paint()
      ..color = const Color(WinterColors.accent)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < 8; i++) {
      final x = size.width * (.72 + i * .025);
      final y =
          size.height *
          (.65 - .1 * math.sin(celebration * math.pi) + i % 2 * .02);
      canvas.drawLine(Offset(x, y), Offset(x + 5, y + 7), paint);
    }
  }
}
