import 'package:flutter/material.dart';

/// Vector 1C LN brand mark used on Splash and Login screens.
class LnBrandMark extends StatelessWidget {
  const LnBrandMark({
    super.key,
    this.width = 110,
    this.height = 92,
    this.lColor = const Color(0xFFF8F5EE),
    this.nColor = const Color(0xFF1F8A5B),
    this.dotColor = const Color(0xFFF2C88C),
  });

  final double width;
  final double height;
  final Color lColor;
  final Color nColor;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _LnBrandMarkPainter(
          lColor: lColor,
          nColor: nColor,
          dotColor: dotColor,
        ),
      ),
    );
  }
}

class _LnBrandMarkPainter extends CustomPainter {
  const _LnBrandMarkPainter({
    required this.lColor,
    required this.nColor,
    required this.dotColor,
  });

  final Color lColor;
  final Color nColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 100.0;
    final sy = size.height / 84.0;
    canvas.save();
    canvas.scale(sx, sy);

    // 1. Slanted L (Soft Bevel)
    final lPath = Path()
      ..moveTo(18, 16)
      ..lineTo(31.5, 16)
      ..lineTo(23.5, 55)
      ..lineTo(45, 55)
      ..lineTo(42.5, 68)
      ..lineTo(8, 68)
      ..close();

    final lFill = Paint()
      ..color = lColor
      ..style = PaintingStyle.fill;
    final lBevel = Paint()
      ..color = lColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(lPath, lFill);
    canvas.drawPath(lPath, lBevel);

    // 2. Slanted N (Soft Bevel)
    final nPath = Path()
      ..moveTo(47, 16)
      ..lineTo(59.5, 16)
      ..lineTo(64, 46)
      ..lineTo(70.5, 16)
      ..lineTo(83, 16)
      ..lineTo(73, 68)
      ..lineTo(60.5, 68)
      ..lineTo(56, 38)
      ..lineTo(49.5, 68)
      ..lineTo(37, 68)
      ..close();

    final nFill = Paint()
      ..color = nColor
      ..style = PaintingStyle.fill;
    final nBevel = Paint()
      ..color = nColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(nPath, nFill);
    canvas.drawPath(nPath, nBevel);

    // 3. Brass Halo + Accent Dot (Top-Right)
    final haloPaint = Paint()
      ..color = dotColor.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final dotPaint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;

    const dotCenter = Offset(91, 20);
    canvas.drawCircle(dotCenter, 7.5, haloPaint);
    canvas.drawCircle(dotCenter, 4.5, dotPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LnBrandMarkPainter oldDelegate) {
    return oldDelegate.lColor != lColor ||
        oldDelegate.nColor != nColor ||
        oldDelegate.dotColor != dotColor;
  }
}
