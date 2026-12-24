import 'dart:math' as math;
import 'package:flutter/material.dart';

class GoogleMapsIcon extends StatelessWidget {
  final double size;

  const GoogleMapsIcon({
    super.key,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GoogleMapsPinPainter(),
      ),
    );
  }
}

class _GoogleMapsPinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.37;
    final r = w * 0.34;

    // Classic map-pin silhouette
    final pinPath = Path();
    // Start at bottom-left tangent point (~145 deg) and arc clockwise to ~35 deg
    const startAngle = 145 * math.pi / 180;
    const sweepAngle = 250 * math.pi / 180;
    pinPath.arcTo(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      startAngle,
      sweepAngle,
      true,
    );
    // Curve down to bottom tip
    final tip = Offset(cx, h * 0.95);
    pinPath.quadraticBezierTo(cx + r * 0.55, h * 0.68, tip.dx, tip.dy);
    pinPath.quadraticBezierTo(cx - r * 0.55, h * 0.68,
        cx + r * math.cos(startAngle), cy + r * math.sin(startAngle));
    pinPath.close();

    canvas.save();
    canvas.clipPath(pinPath);

    // Base green fill (bottom / lower-right)
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFF34A853),
    );

    // Top-right / middle-right blue section
    final bluePath = Path()
      ..moveTo(cx, cy)
      ..lineTo(cx, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.56)
      ..lineTo(cx - r * 0.1, h * 0.56)
      ..close();
    canvas.drawPath(bluePath, Paint()..color = const Color(0xFF4285F4));

    // Top-left red section
    final redPath = Path()
      ..moveTo(cx, cy)
      ..lineTo(0, h * 0.34)
      ..lineTo(0, 0)
      ..lineTo(cx + r * 0.25, 0)
      ..close();
    canvas.drawPath(redPath, Paint()..color = const Color(0xFFEA4335));

    // Middle-left yellow section
    final yellowPath = Path()
      ..moveTo(cx, cy)
      ..lineTo(0, h * 0.32)
      ..lineTo(0, h * 0.66)
      ..lineTo(cx * 0.92, h * 0.66)
      ..close();
    canvas.drawPath(yellowPath, Paint()..color = const Color(0xFFFBBC04));

    canvas.restore();

    // Crisp white inner circle
    canvas.drawCircle(
      Offset(cx, cy),
      r * 0.42,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
