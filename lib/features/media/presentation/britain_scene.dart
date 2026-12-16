import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../application/britain_theme.dart';
import '../application/scene_contract.dart';
import '../application/winter_clock.dart';
import 'britain_artwork.dart';

/// Shared-platform content player. Catalogue publication is the separate #54 gate.
class BritainScene extends StatefulWidget {
  const BritainScene({
    this.preset = BritainPreset.westminster,
    this.timeOfDay = BritainTimeOfDay.daylight,
    this.paused = false,
    this.reducedMotion = false,
    this.revealing = false,
    this.celebration = 0,
    super.key,
  });
  final BritainPreset preset;
  final BritainTimeOfDay timeOfDay;
  final bool paused, reducedMotion, revealing;
  final int celebration;
  @override
  State<BritainScene> createState() => _BritainSceneState();
}

class _BritainSceneState extends State<BritainScene>
    with WidgetsBindingObserver {
  final time = WinterClock();
  final artwork = BritainArtwork();
  late BritainPreset preset;
  late BritainTimeOfDay lighting;
  ({BritainPreset preset, BritainTimeOfDay lighting})? pending;
  int previousFrame = 0;
  bool foreground = true;

  @override
  void initState() {
    super.initState();
    preset = widget.preset;
    lighting = widget.timeOfDay;
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    time.addListener(tick);
    unawaited(
      artwork.prepare().then((_) {
        if (mounted) {
          setState(() {});
          sync();
        }
      }),
    );
  }

  void tick() {
    final wrapped = time.frame < previousFrame;
    previousFrame = time.frame;
    if (pending != null &&
        !widget.revealing &&
        wrapped &&
        time.celebrationProgress == null) {
      final next = pending!;
      pending = null;
      setState(() => select(next));
    }
  }

  void select(({BritainPreset preset, BritainTimeOfDay lighting}) next) {
    preset = next.preset;
    lighting = next.lighting;
    previousFrame = 0;
    time.reset();
  }

  bool get staticMode =>
      widget.reducedMotion ||
      MediaQuery.disableAnimationsOf(context) ||
      artwork.host.cacheFailed;
  void sync() {
    // Static posters have no loop boundary. Reveal remains the transition gate.
    if (pending != null && !widget.revealing && staticMode) {
      final next = pending!;
      setState(() {
        pending = null;
        select(next);
      });
    }
    if (foreground &&
        !widget.paused &&
        !widget.revealing &&
        !staticMode &&
        TickerMode.valuesOf(context).enabled) {
      time.repeat();
    } else {
      time.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(BritainScene old) {
    super.didUpdateWidget(old);
    if (widget.preset == preset && widget.timeOfDay == lighting) {
      pending = null;
    } else if (widget.revealing || pending != null) {
      pending = (preset: widget.preset, lighting: widget.timeOfDay);
    } else {
      select((preset: widget.preset, lighting: widget.timeOfDay));
    }
    if (old.celebration != widget.celebration) {
      time.celebrate();
    }
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    time.removeListener(tick);
    time.dispose();
    artwork.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ExcludeSemantics(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: BritainFramePainter(
                artwork,
                preset,
                time,
                static: staticMode,
                timeOfDay: lighting,
              ),
            ),
          ),
        ),
      ),
      if (!staticMode)
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ValueListenableBuilder<bool>(
                valueListenable: time.introVisible,
                builder: (context, visible, _) => visible
                    ? TextButton(
                        onPressed: time.skipIntro,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xfffaf4e5),
                          backgroundColor: const Color(0xaa20374c),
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

class BritainFramePainter extends CustomPainter {
  BritainFramePainter(
    this.artwork,
    this.preset,
    this.time, {
    required this.static,
    this.timeOfDay = BritainTimeOfDay.daylight,
  }) : super(repaint: time);
  final BritainArtwork artwork;
  final BritainPreset preset;
  final WinterClock time;
  final bool static;
  final BritainTimeOfDay timeOfDay;
  SceneRole get role => static
      ? SceneRole.poster
      : time.celebrationProgress != null
      ? SceneRole.celebration
      : time.introVisible.value
      ? SceneRole.intro
      : SceneRole.ambient;
  double get seconds => switch (role) {
    SceneRole.poster => 0,
    SceneRole.intro => time.introProgress * 6,
    SceneRole.celebration => time.celebrationProgress! * 3,
    SceneRole.ambient => time.seconds,
  };
  double get ambientSeconds => static ? 0 : time.seconds;
  @override
  void paint(Canvas canvas, Size size) => artwork.paint(
    canvas,
    size,
    preset,
    role,
    seconds,
    ambientSeconds: ambientSeconds,
    timeOfDay: timeOfDay,
  );
  @override
  bool shouldRepaint(BritainFramePainter old) =>
      old.artwork != artwork ||
      old.preset != preset ||
      old.static != static ||
      old.timeOfDay != timeOfDay ||
      old.time != time;
}
