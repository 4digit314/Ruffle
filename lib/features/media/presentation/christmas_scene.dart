import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../application/christmas_theme.dart';
import '../application/scene_contract.dart';
import '../application/winter_clock.dart';
import '../application/winter_theme.dart';
import 'christmas_artwork.dart';

/// Shared-platform content player. Catalogue publication is the separate #54 gate.
class ChristmasScene extends StatefulWidget {
  const ChristmasScene({
    this.preset = ChristmasPreset.tree,
    this.timeOfDay = ChristmasTimeOfDay.lateEvening,
    this.paused = false,
    this.reducedMotion = false,
    this.revealing = false,
    this.celebration = 0,
    super.key,
  });
  final ChristmasPreset preset;
  final ChristmasTimeOfDay timeOfDay;
  final bool paused, reducedMotion, revealing;
  final int celebration;
  @override
  State<ChristmasScene> createState() => _ChristmasSceneState();
}

class _ChristmasSceneState extends State<ChristmasScene>
    with WidgetsBindingObserver {
  final time = WinterClock();
  final artwork = ChristmasArtwork();
  late ChristmasPreset preset;
  late List<WinterFlake> snow;
  late ChristmasTimeOfDay lighting;
  ({ChristmasPreset preset, ChristmasTimeOfDay lighting})? pending;
  int previousFrame = 0;
  bool foreground = true;

  @override
  void initState() {
    super.initState();
    preset = widget.preset;
    lighting = widget.timeOfDay;
    snow = christmasSnow(preset);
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

  void select(({ChristmasPreset preset, ChristmasTimeOfDay lighting}) next) {
    preset = next.preset;
    lighting = next.lighting;
    snow = christmasSnow(next.preset);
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
  void didUpdateWidget(ChristmasScene old) {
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
              painter: ChristmasFramePainter(
                artwork,
                preset,
                snow,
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

class ChristmasFramePainter extends CustomPainter {
  ChristmasFramePainter(
    this.artwork,
    this.preset,
    this.snow,
    this.time, {
    required this.static,
    this.timeOfDay = ChristmasTimeOfDay.lateEvening,
  }) : super(repaint: time);
  final ChristmasArtwork artwork;
  final ChristmasPreset preset;
  final List<WinterFlake> snow;
  final WinterClock time;
  final bool static;
  final ChristmasTimeOfDay timeOfDay;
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
    snow,
    ambientSeconds: ambientSeconds,
    timeOfDay: timeOfDay,
  );
  @override
  bool shouldRepaint(ChristmasFramePainter old) =>
      old.artwork != artwork ||
      old.preset != preset ||
      old.static != static ||
      old.timeOfDay != timeOfDay ||
      old.time != time ||
      old.snow != snow;
}
