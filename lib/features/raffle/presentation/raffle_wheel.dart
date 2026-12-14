import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// A fixed visual sample, independent of ticket selection and pool size.
class RaffleWheel extends StatelessWidget {
  const RaffleWheel({required this.turns, super.key});
  final double turns;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 170,
      child: CustomPaint(
        painter: _WheelPainter(turns),
        size: const Size(520, 170),
      ),
    ),
  );
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.turns);
  final double turns;
  @override
  void paint(Canvas canvas, Size size) {
    final radius = min(size.width / 2, size.height - 12);
    final center = Offset(size.width / 2, size.height - 4);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    const colors = [
      Color(0xff17677d),
      Color(0xff296c96),
      Color(0xff765f99),
      Color(0xffb27651),
    ];
    for (var i = 0; i < 24; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * pi / 12 + turns * 2 * pi,
        pi / 12,
        true,
        Paint()..color = colors[i % colors.length],
      );
    }
    canvas.drawCircle(
      center,
      radius * .22,
      Paint()..color = const Color(0xff102635),
    );
    canvas.restore();
    final pointer = Path()
      ..moveTo(center.dx - 12, 0)
      ..lineTo(center.dx + 12, 0)
      ..lineTo(center.dx, 24)
      ..close();
    canvas.drawPath(pointer, Paint()..color = const Color(0xffffe4a3));
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.turns != turns;
}
