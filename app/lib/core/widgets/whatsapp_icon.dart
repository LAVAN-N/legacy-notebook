import 'package:flutter/material.dart';

/// Lightweight vector WhatsApp glyph rendered with [CustomPainter] so no extra
/// icon package dependency is required.
class WhatsAppIcon extends StatelessWidget {
  const WhatsAppIcon({
    super.key,
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WhatsAppIconPainter(color: color),
      ),
    );
  }
}

class _WhatsAppIconPainter extends CustomPainter {
  const _WhatsAppIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bubble = Path()
      ..moveTo(12.0 * s, 2.5 * s)
      ..cubicTo(6.75 * s, 2.5 * s, 2.5 * s, 6.65 * s, 2.5 * s, 11.75 * s)
      ..cubicTo(2.5 * s, 13.55 * s, 3.05 * s, 15.2 * s, 4.0 * s, 16.65 * s)
      ..lineTo(2.7 * s, 21.3 * s)
      ..lineTo(7.55 * s, 20.0 * s)
      ..cubicTo(8.9 * s, 20.65 * s, 10.4 * s, 21.0 * s, 12.0 * s, 21.0 * s)
      ..cubicTo(17.25 * s, 21.0 * s, 21.5 * s, 16.85 * s, 21.5 * s, 11.75 * s)
      ..cubicTo(21.5 * s, 6.65 * s, 17.25 * s, 2.5 * s, 12.0 * s, 2.5 * s)
      ..close();
    canvas.drawPath(bubble, stroke);

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final phone = Path()
      ..moveTo(9.1 * s, 7.6 * s)
      ..cubicTo(8.85 * s, 7.6 * s, 8.45 * s, 7.75 * s, 8.15 * s, 8.05 * s)
      ..cubicTo(7.7 * s, 8.5 * s, 7.5 * s, 9.2 * s, 7.65 * s, 10.0 * s)
      ..cubicTo(7.9 * s, 11.35 * s, 8.75 * s, 12.8 * s, 10.0 * s, 14.0 * s)
      ..cubicTo(11.25 * s, 15.2 * s, 12.7 * s, 16.0 * s, 14.05 * s, 16.2 * s)
      ..cubicTo(14.85 * s, 16.3 * s, 15.55 * s, 16.05 * s, 16.0 * s, 15.6 * s)
      ..cubicTo(16.25 * s, 15.35 * s, 16.4 * s, 14.95 * s, 16.4 * s, 14.65 * s)
      ..cubicTo(16.4 * s, 14.4 * s, 16.25 * s, 14.25 * s, 16.0 * s, 14.12 * s)
      ..lineTo(14.35 * s, 13.3 * s)
      ..cubicTo(14.1 * s, 13.18 * s, 13.85 * s, 13.25 * s, 13.65 * s, 13.48 * s)
      ..lineTo(13.05 * s, 14.18 * s)
      ..cubicTo(12.25 * s, 13.85 * s, 11.45 * s, 13.25 * s, 10.8 * s, 12.55 * s)
      ..cubicTo(10.25 * s, 11.95 * s, 9.85 * s, 11.3 * s, 9.6 * s, 10.7 * s)
      ..lineTo(10.25 * s, 10.05 * s)
      ..cubicTo(10.45 * s, 9.85 * s, 10.5 * s, 9.6 * s, 10.4 * s, 9.35 * s)
      ..lineTo(9.65 * s, 7.95 * s)
      ..cubicTo(9.52 * s, 7.72 * s, 9.32 * s, 7.6 * s, 9.1 * s, 7.6 * s)
      ..close();
    canvas.drawPath(phone, fill);
  }

  @override
  bool shouldRepaint(covariant _WhatsAppIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
