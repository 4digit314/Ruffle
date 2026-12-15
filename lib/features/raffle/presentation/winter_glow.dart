import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Decorative bundled background. It has no connection to raffle selection.
class WinterGlow extends StatefulWidget {
  const WinterGlow({
    this.paused = false,
    this.reducedMotion = false,
    super.key,
  });

  final bool paused, reducedMotion;

  @override
  State<WinterGlow> createState() => _WinterGlowState();
}

class _WinterGlowState extends State<WinterGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 32),
  );

  void updateMotion() {
    final stopped =
        widget.paused ||
        widget.reducedMotion ||
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    if (stopped) {
      drift.stop();
    } else if (!drift.isAnimating) {
      drift.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    updateMotion();
  }

  @override
  void didUpdateWidget(WinterGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateMotion();
  }

  @override
  void dispose() {
    drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: drift,
        builder: (_, _) => CustomPaint(
          painter: WinterGlowPainter(drift.value),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class WinterGlowPainter extends CustomPainter {
  const WinterGlowPainter(this.phase);
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff08182e), Color(0xff123e4b), Color(0xff172441)],
        ).createShader(bounds),
    );
    final wave = math.sin(phase * math.pi * 2);
    for (var band = 0; band < 3; band++) {
      final y = size.height * (.13 + band * .09);
      final ribbon = Path()
        ..moveTo(-size.width * .1, y)
        ..cubicTo(
          size.width * .25,
          y + size.height * (.16 + wave * .025),
          size.width * .65,
          y - size.height * .18,
          size.width * 1.1,
          y,
        )
        ..lineTo(size.width * 1.1, y + size.height * .14)
        ..cubicTo(
          size.width * .65,
          y - size.height * .05,
          size.width * .25,
          y + size.height * .23,
          -size.width * .1,
          y + size.height * .09,
        )
        ..close();
      canvas.drawPath(
        ribbon,
        Paint()..color = const Color(0xff67ceb8).withValues(alpha: .045),
      );
    }
    for (var i = 0; i < 44; i++) {
      final x =
          ((i * .61803398875) % 1) * size.width +
          math.sin(phase * math.pi * 2 + i) * size.width * .012;
      final y = ((i * .41421356237 + phase) % 1) * (size.height + 12) - 6;
      canvas.drawCircle(
        Offset(x, y),
        1.2 + i % 3 * .65,
        Paint()
          ..color = const Color(0xffe6f4f2)
              .withValues(alpha: .22 + i % 4 * .08),
      );
    }
    final hill = Path()
      ..moveTo(0, size.height * .89)
      ..quadraticBezierTo(
        size.width * .4,
        size.height * .78,
        size.width,
        size.height * .94,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      hill,
      Paint()..color = const Color(0xffd4eeea).withValues(alpha: .08),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(WinterGlowPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
