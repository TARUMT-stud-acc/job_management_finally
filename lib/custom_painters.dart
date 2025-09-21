import 'package:flutter/material.dart';

class EnhancedSignaturePainter extends CustomPainter {
  final List<Offset> points;

  EnhancedSignaturePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    Path path = Path();
    for (int i = 0; i < points.length; i++) {
      if (points[i] != Offset.infinite) {
        if (i == 0 || (i > 0 && points[i - 1] == Offset.infinite)) {
          path.moveTo(points[i].dx, points[i].dy);
        } else {
          path.lineTo(points[i].dx, points[i].dy);
        }
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}

class ConfettiPainter extends CustomPainter {
  final double animationValue;

  ConfettiPainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final random = [0.1, 0.3, 0.5, 0.7, 0.9]; // Fixed values for consistent animation

    for (int i = 0; i < 50; i++) {
      final paint = Paint()
        ..color = [
          const Color(0xFF3B4CB8),
          const Color(0xFF10B981),
          const Color(0xFFF59E0B),
          const Color(0xFFEF4444),
          const Color(0xFF8B5CF6),
        ][i % 5];

      final x = size.width * random[i % 5];
      final y = size.height * animationValue + (i * 10);

      if (y < size.height + 20) {
        canvas.drawCircle(Offset(x, y), 4, paint);
      }
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}