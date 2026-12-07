import 'dart:math' as math;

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
    } else if (sign == 'thumb-up' || sign == 'thumb-down') {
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
    } else {
      _additionalSign(canvas, stroke);
    }
    canvas.restore();
  }

  void _additionalSign(Canvas canvas, Paint stroke) {
    final motion = Paint()
      ..color = color.withValues(alpha: .72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (sign) {
      case 'stop':
        _palm(canvas, stroke);
      case 'come-here':
        canvas.drawPath(
          Path()
            ..moveTo(13, 57)
            ..quadraticBezierTo(12, 31, 24, 21)
            ..lineTo(24, 15)
            ..quadraticBezierTo(34, 12, 39, 19)
            ..lineTo(48, 23)
            ..lineTo(50, 57),
          stroke,
        );
        canvas.save();
        canvas.translate(29, -1);
        canvas.scale(.52, .52);
        canvas.rotate(math.pi / 12);
        _palm(canvas, stroke);
        canvas.restore();
        final sweep = Path()
          ..moveTo(56, 32)
          ..quadraticBezierTo(46, 45, 28, 38);
        canvas.drawPath(sweep, motion);
        _arrowHead(canvas, const Offset(28, 38), const Offset(39, 41), motion);
      case 'buddy-up':
        _index(canvas, stroke, const Offset(3, 0));
        canvas.save();
        canvas.translate(64, 0);
        canvas.scale(-1, 1);
        _index(canvas, stroke, const Offset(3, 0));
        canvas.restore();
        _arrow(canvas, const Offset(14, 30), const Offset(25, 30), motion);
        _arrow(canvas, const Offset(50, 30), const Offset(39, 30), motion);
      case 'watch':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13, 10, 40, 23),
            const Radius.circular(9),
          ),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(15, 21)
            ..lineTo(25, 21)
            ..quadraticBezierTo(32, 29, 38, 21)
            ..lineTo(51, 21)
            ..moveTo(8, 56)
            ..lineTo(11, 42)
            ..lineTo(24, 18)
            ..quadraticBezierTo(29, 14, 30, 20)
            ..lineTo(21, 40)
            ..lineTo(35, 23)
            ..quadraticBezierTo(40, 19, 41, 25)
            ..lineTo(29, 45)
            ..quadraticBezierTo(27, 55, 19, 57),
          stroke,
        );
      case 'slow-down':
        canvas.save();
        canvas.translate(4, 3);
        canvas.scale(.86, .86);
        _flatHand(canvas, stroke);
        canvas.restore();
        _arrow(canvas, const Offset(54, 46), const Offset(54, 24), motion);
        _arrowHead(canvas, const Offset(54, 46), const Offset(54, 34), motion);
      case 'level-off':
        canvas.save();
        canvas.translate(0, -8);
        _flatHand(canvas, stroke);
        canvas.restore();
        _arrow(canvas, const Offset(12, 53), const Offset(51, 53), motion);
        _arrowHead(canvas, const Offset(12, 53), const Offset(24, 53), motion);
      case 'something-wrong':
        canvas.save();
        canvas.translate(32, 32);
        canvas.rotate(-math.pi / 10);
        canvas.translate(-32, -32);
        _flatHand(canvas, stroke);
        canvas.restore();
        final rock = Path()
          ..moveTo(49, 43)
          ..quadraticBezierTo(37, 59, 21, 47);
        canvas.drawPath(rock, motion);
        _arrowHead(canvas, const Offset(21, 47), const Offset(32, 55), motion);
        _arrowHead(canvas, const Offset(49, 43), const Offset(42, 52), motion);
      case 'ear':
        canvas.drawPath(
          Path()
            ..moveTo(17, 15)
            ..cubicTo(19, 4, 39, 6, 43, 16)
            ..cubicTo(49, 30, 32, 34, 33, 40)
            ..quadraticBezierTo(31, 51, 22, 46)
            ..quadraticBezierTo(17, 44, 18, 38)
            ..moveTo(24, 18)
            ..quadraticBezierTo(31, 9, 37, 20)
            ..quadraticBezierTo(40, 27, 29, 31)
            ..lineTo(28, 37),
          stroke,
        );
        canvas.save();
        canvas.translate(15, 36);
        canvas.rotate(-math.pi / 2);
        canvas.scale(.65, .65);
        _index(canvas, stroke, Offset.zero);
        canvas.restore();
      case 'cold':
        canvas.drawPath(
          Path()
            ..moveTo(8, 55)
            ..lineTo(9, 31)
            ..quadraticBezierTo(10, 24, 22, 21)
            ..lineTo(24, 15)
            ..moveTo(40, 15)
            ..lineTo(42, 21)
            ..quadraticBezierTo(54, 24, 55, 31)
            ..lineTo(56, 55),
          stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(11, 38)
            ..quadraticBezierTo(11, 51, 19, 52)
            ..lineTo(47, 35)
            ..quadraticBezierTo(51, 29, 46, 28)
            ..lineTo(24, 40)
            ..moveTo(53, 38)
            ..quadraticBezierTo(53, 52, 46, 54)
            ..lineTo(32, 46)
            ..moveTo(23, 41)
            ..lineTo(17, 36)
            ..quadraticBezierTo(13, 31, 17, 29)
            ..lineTo(32, 36),
          stroke,
        );
    }
  }

  void _palm(Canvas canvas, Paint stroke) {
    canvas.drawPath(
      Path()
        ..moveTo(20, 57)
        ..lineTo(18, 47)
        ..lineTo(9, 34)
        ..quadraticBezierTo(7, 29, 12, 29)
        ..lineTo(19, 34)
        ..lineTo(19, 17)
        ..quadraticBezierTo(19, 12, 24, 13)
        ..lineTo(26, 10)
        ..quadraticBezierTo(29, 5, 33, 9)
        ..quadraticBezierTo(38, 7, 40, 13)
        ..quadraticBezierTo(47, 12, 48, 19)
        ..lineTo(48, 39)
        ..quadraticBezierTo(48, 47, 42, 51)
        ..lineTo(42, 57)
        ..close()
        ..moveTo(26, 13)
        ..lineTo(26, 29)
        ..moveTo(33, 10)
        ..lineTo(33, 28)
        ..moveTo(40, 14)
        ..lineTo(40, 29),
      stroke,
    );
  }

  void _flatHand(Canvas canvas, Paint stroke) {
    canvas.drawPath(
      Path()
        ..moveTo(6, 36)
        ..lineTo(19, 35)
        ..quadraticBezierTo(23, 29, 29, 29)
        ..lineTo(48, 24)
        ..quadraticBezierTo(54, 24, 52, 28)
        ..lineTo(37, 34)
        ..lineTo(55, 31)
        ..quadraticBezierTo(60, 33, 56, 36)
        ..lineTo(39, 39)
        ..lineTo(53, 40)
        ..quadraticBezierTo(57, 43, 52, 45)
        ..lineTo(34, 46)
        ..lineTo(44, 50)
        ..quadraticBezierTo(46, 55, 41, 54)
        ..lineTo(20, 47)
        ..lineTo(6, 47)
        ..close(),
      stroke,
    );
  }

  void _index(Canvas canvas, Paint stroke, Offset offset) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.drawPath(
      Path()
        ..moveTo(9, 56)
        ..lineTo(7, 43)
        ..quadraticBezierTo(7, 35, 14, 36)
        ..lineTo(14, 15)
        ..quadraticBezierTo(17, 9, 20, 15)
        ..lineTo(20, 34)
        ..quadraticBezierTo(27, 31, 27, 39)
        ..lineTo(26, 55)
        ..close(),
      stroke,
    );
    canvas.restore();
  }

  void _arrow(Canvas canvas, Offset base, Offset tip, Paint stroke) {
    canvas.drawLine(base, tip, stroke);
    _arrowHead(canvas, tip, base, stroke);
  }

  void _arrowHead(Canvas canvas, Offset tip, Offset from, Paint stroke) {
    final delta = tip - from;
    final direction = delta / delta.distance;
    final side = Offset(-direction.dy, direction.dx);
    final rear = tip - direction * 5;
    canvas.drawLine(tip, rear + side * 3, stroke);
    canvas.drawLine(tip, rear - side * 3, stroke);
  }

  @override
  bool shouldRepaint(DivingSignIllustration oldDelegate) =>
      sign != oldDelegate.sign || color != oldDelegate.color;
}
