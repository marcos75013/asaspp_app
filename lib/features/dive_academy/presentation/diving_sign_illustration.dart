import 'package:flutter/material.dart';

/// Original diagrams for the local exercise. The card supplies the text equivalent.
class DivingSignIllustration extends CustomPainter {
  const DivingSignIllustration(this.sign, this.color);
  final String sign;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (sign == 'finger-ring') {
      final hand = Path()
        ..moveTo(27, 55)
        ..lineTo(28, 48)
        ..cubicTo(32, 45, 37, 43, 41, 38)
        ..lineTo(54, 22)
        ..cubicTo(57, 18, 53, 14, 50, 17)
        ..lineTo(41, 27)
        ..lineTo(54, 12)
        ..cubicTo(57, 8, 52, 4, 49, 8)
        ..lineTo(34, 24)
        ..lineTo(45, 10)
        ..cubicTo(48, 6, 43, 3, 40, 6)
        ..lineTo(25, 23)
        ..cubicTo(18, 17, 9, 20, 7, 28)
        ..cubicTo(4, 37, 9, 43, 15, 47)
        ..lineTo(14, 55)
        ..close();
      canvas.drawPath(hand, stroke);
      canvas.drawOval(const Rect.fromLTWH(13, 26, 13, 14), stroke);
    } else {
      if (sign == 'thumb-down') {
        canvas.translate(0, 64);
        canvas.scale(1, -1);
      }
      final hand = Path()
        ..moveTo(11, 34)
        ..lineTo(21, 33)
        ..lineTo(29, 22)
        ..lineTo(31, 11)
        ..cubicTo(32, 5, 39, 7, 40, 12)
        ..cubicTo(41, 17, 39, 24, 38, 27)
        ..lineTo(51, 27)
        ..cubicTo(57, 27, 57, 33, 54, 35)
        ..cubicTo(57, 38, 55, 42, 52, 43)
        ..cubicTo(54, 46, 52, 50, 49, 50)
        ..cubicTo(50, 54, 47, 57, 43, 57)
        ..lineTo(29, 57)
        ..lineTo(20, 53)
        ..lineTo(11, 53)
        ..close()
        ..moveTo(21, 33)
        ..lineTo(20, 53)
        ..moveTo(48, 35)
        ..lineTo(54, 35)
        ..moveTo(47, 43)
        ..lineTo(52, 43)
        ..moveTo(45, 50)
        ..lineTo(49, 50);
      canvas.drawPath(hand, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DivingSignIllustration oldDelegate) =>
      sign != oldDelegate.sign || color != oldDelegate.color;
}
