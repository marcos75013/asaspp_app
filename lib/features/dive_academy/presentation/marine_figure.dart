import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Original field-guide drawings. Geometry uses a 320 × 180 artboard.
class MarineFigure extends StatelessWidget {
  const MarineFigure({
    super.key,
    required this.figure,
    required this.description,
  });
  final String figure;
  final String description;

  @override
  Widget build(BuildContext context) => Semantics(
    label: description,
    image: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: CustomPaint(painter: _MarinePainter(figure)),
      ),
    ),
  );
}

class _MarinePainter extends CustomPainter {
  const _MarinePainter(this.figure);
  final String figure;
  static const sand = Color(0xffc7ba8d);

  void stroke(Canvas c, Path p, Color color, double width) => c.drawPath(
    p,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  void eye(Canvas c, Offset at) {
    c.drawCircle(at, 5, Paint()..color = const Color(0xffe6d994));
    c.drawCircle(at, 2.5, Paint()..color = const Color(0xff102432));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 180);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 320, 180),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff124454), Color(0xff081e2c)],
        ).createShader(const Rect.fromLTWH(0, 0, 320, 180)),
    );
    final floor = Path()
      ..moveTo(0, 160)
      ..quadraticBezierTo(80, 140, 160, 161)
      ..quadraticBezierTo(240, 149, 320, 165)
      ..lineTo(320, 180)
      ..lineTo(0, 180)
      ..close();
    canvas.drawPath(floor, Paint()..color = const Color(0xff284953));
    switch (figure) {
      case 'v01':
        _fish(canvas, 'grouper');
        break;
      case 'v02':
        _eel(canvas, true);
        break;
      case 'v03':
        _octopus(canvas);
        break;
      case 'v04':
        _eel(canvas, false);
        break;
      case 'v05':
        _fish(canvas, 'seabream');
        break;
      case 'v06':
        _fish(canvas, 'gilthead');
        break;
      case 'v07':
        _fish(canvas, 'scorpion');
        break;
      case 'v08':
        _slug(canvas);
        break;
      case 'v09':
        _grass(canvas);
        break;
      case 'v10':
        _coral(canvas, true);
        break;
      case 'v11':
        _coral(canvas, false);
        break;
      case 'v12':
        _seahorse(canvas);
        break;
    }
    canvas.restore();
  }

  void _fish(Canvas c, String kind) {
    final heavy = kind == 'grouper' || kind == 'scorpion';
    final body = Rect.fromLTWH(70, heavy ? 55 : 48, 190, heavy ? 88 : 100);
    final color = switch (kind) {
      'grouper' => const Color(0xff8c815a),
      'scorpion' => const Color(0xffb96547),
      _ => const Color(0xffbac9c8),
    };
    final tail = Path()
      ..moveTo(85, 85)
      ..lineTo(40, 58)
      ..quadraticBezierTo(kind == 'grouper' ? 22 : 65, 100, 40, 140)
      ..lineTo(85, 115)
      ..close();
    c.drawPath(tail, Paint()..color = color);
    if (kind == 'grouper') {
      stroke(
        c,
        Path()
          ..moveTo(40, 58)
          ..quadraticBezierTo(22, 100, 40, 140),
        const Color(0xfff0e2c9),
        3,
      );
    }
    c.drawOval(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [color, const Color(0xffe0cba6)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(body),
    );
    final dorsal = Path()..moveTo(95, 65);
    for (var i = 0; i < 9; i++) {
      dorsal.lineTo(
        100 + i * 14,
        kind == 'scorpion' ? 30 + (i % 2) * 8 : 42 + (i % 2) * 4,
      );
      dorsal.lineTo(107 + i * 14, 58);
    }
    dorsal
      ..lineTo(235, 78)
      ..close();
    c.drawPath(dorsal, Paint()..color = color.withValues(alpha: .9));
    c.drawOval(
      const Rect.fromLTWH(171, 104, 35, 13),
      Paint()..color = color.withValues(alpha: .8),
    );
    stroke(
      c,
      Path()
        ..moveTo(225, 74)
        ..quadraticBezierTo(208, 100, 228, 124),
      const Color(0xff52666a),
      2,
    );
    stroke(
      c,
      Path()
        ..moveTo(249, 104)
        ..lineTo(261, 106),
      const Color(0xff4a3b2b),
      2,
    );
    eye(c, const Offset(238, 85));
    if (kind == 'seabream') {
      c.drawOval(
        const Rect.fromLTWH(79, 75, 13, 51),
        Paint()..color = const Color(0xff233d49),
      );
      for (var i = 0; i < 8; i++) {
        stroke(
          c,
          Path()
            ..moveTo(105 + i * 14, 67)
            ..lineTo(108 + i * 14, 102),
          const Color(0xff7a8a8b),
          1.5,
        );
      }
    }
    if (kind == 'gilthead') {
      stroke(
        c,
        Path()
          ..moveTo(246, 69)
          ..lineTo(255, 87),
        const Color(0xffffd66b),
        7,
      );
      c.drawOval(
        const Rect.fromLTWH(213, 82, 11, 25),
        Paint()..color = const Color(0xff233640),
      );
    }
    if (kind == 'grouper') {
      for (var i = 0; i < 18; i++) {
        c.drawOval(
          Rect.fromLTWH(100 + (i % 6) * 22, 78 + (i ~/ 6) * 18, 9, 5),
          Paint()..color = sand,
        );
      }
      for (var dy in [-13.0, 0.0, 13.0]) {
        stroke(
          c,
          Path()
            ..moveTo(234, 85)
            ..lineTo(218, 85 + dy),
          sand,
          2,
        );
      }
    }
    if (kind == 'scorpion') {
      for (var i = 0; i < 9; i++) {
        c.drawCircle(
          Offset(107 + i * 14, 92 + (i % 3) * 12),
          5,
          Paint()..color = const Color(0xffe49a68),
        );
        stroke(
          c,
          Path()
            ..moveTo(215 + i * 4, 130)
            ..lineTo(209 + i * 4, 140 + (i % 2) * 5),
          color,
          3,
        );
      }
    }
  }

  void _eel(Canvas c, bool moray) {
    final p = Path()
      ..moveTo(53, 137)
      ..cubicTo(98, 155, 105, 82, 153, 95)
      ..cubicTo(205, 113, 188, 51, 257, 64);
    stroke(c, p, const Color(0xff111e27), 32);
    stroke(c, p, moray ? const Color(0xff756543) : const Color(0xff81979a), 26);
    c.drawOval(
      const Rect.fromLTWH(233, 47, 50, 30),
      Paint()
        ..color = moray ? const Color(0xff756543) : const Color(0xff81979a),
    );
    if (moray) {
      final curve = p.computeMetrics().first;
      for (var i = 0; i < 20; i++) {
        final tangent = curve.getTangentForOffset(curve.length * (i + 1) / 22)!;
        final normal =
            Offset(-tangent.vector.dy, tangent.vector.dx) * (i.isEven ? 4 : -4);
        c.drawOval(
          Rect.fromCenter(
            center: tangent.position + normal,
            width: 7,
            height: 4,
          ),
          Paint()..color = const Color(0xffe1c98d),
        );
      }
      stroke(
        c,
        Path()
          ..moveTo(277, 60)
          ..lineTo(281, 54),
        sand,
        3,
      );
    } else {
      c.drawOval(
        const Rect.fromLTWH(218, 69, 18, 24),
        Paint()..color = const Color(0xff627f89),
      );
    }
    stroke(
      c,
      Path()
        ..moveTo(258, 70)
        ..lineTo(281, 69),
      const Color(0xff293a42),
      2,
    );
    eye(c, const Offset(263, 57));
  }

  void _octopus(Canvas c) {
    const color = Color(0xffc68c69);
    for (var i = 0; i < 8; i++) {
      final x = 45 + i * 32.0;
      final p = Path()
        ..moveTo(145 + (i - 3.5) * 6, 96)
        ..cubicTo(x, 112, x + (i.isEven ? -20 : 20), 158, x, 145);
      stroke(c, p, color, 10);
      c.drawCircle(
        Offset(x, 145),
        2.5,
        Paint()..color = const Color(0xfff2d1aa),
      );
    }
    c.drawOval(
      const Rect.fromLTWH(116, 28, 69, 85),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffdca777), Color(0xff9f634b)],
        ).createShader(const Rect.fromLTWH(116, 28, 69, 85)),
    );
    eye(c, const Offset(128, 91));
    eye(c, const Offset(175, 91));
  }

  void _slug(Canvas c) {
    c.drawOval(
      const Rect.fromLTWH(70, 118, 184, 30),
      Paint()..color = const Color(0xffb894d9),
    );
    for (var i = 0; i < 6; i++) {
      final x = 94 + i * 23.0;
      stroke(
        c,
        Path()
          ..moveTo(x, 127)
          ..quadraticBezierTo(x - 15, 91, x - 10, 74 - (i % 2) * 8),
        const Color(0xffaa64c1),
        9,
      );
      stroke(
        c,
        Path()
          ..moveTo(x + 7, 127)
          ..quadraticBezierTo(x + 15, 97, x + 11, 84),
        const Color(0xffce8be4),
        7,
      );
    }
    for (var i = 0; i < 2; i++) {
      final x = 239 + i * 12.0;
      stroke(
        c,
        Path()
          ..moveTo(x, 126)
          ..lineTo(x + 10, 84),
        const Color(0xffb894d9),
        5,
      );
      for (var j = 0; j < 4; j++) {
        stroke(
          c,
          Path()
            ..moveTo(x + 4 + j, 91 + j * 5.0)
            ..lineTo(x + 13 + j, 92 + j * 5.0),
          const Color(0xffe3b4ee),
          1.5,
        );
      }
    }
  }

  void _grass(Canvas c) {
    stroke(
      c,
      Path()
        ..moveTo(45, 161)
        ..quadraticBezierTo(160, 150, 275, 166),
      const Color(0xff92734b),
      9,
    );
    for (var g = 0; g < 4; g++) {
      final root = 70 + g * 60.0;
      for (var i = 0; i < 5; i++) {
        final tip = root + (i - 2) * 16;
        stroke(
          c,
          Path()
            ..moveTo(root, 159)
            ..quadraticBezierTo(
              root + (i - 2) * 4,
              95,
              tip,
              37 + (i % 3) * 12.0,
            ),
          Color.lerp(const Color(0xff3e8b59), const Color(0xff9fbc69), i / 5)!,
          6,
        );
      }
    }
  }

  void _coral(Canvas c, bool fan) {
    final color = fan ? const Color(0xffaf548e) : const Color(0xffdc6556);
    final branches = fan ? 7 : 4;
    for (var i = 0; i < branches; i++) {
      final x = fan ? 65 + i * 31.0 : 100 + i * 38.0;
      final y = fan ? 48 + (i - 3).abs() * 10.0 : 55 + (i % 2) * 30.0;
      final p = Path()
        ..moveTo(160, 161)
        ..quadraticBezierTo(157 + (i - branches / 2) * 14, 105, x, y);
      stroke(c, p, color, fan ? 5 : 9);
      for (var j = 0; j < 3; j++) {
        final bx = 160 + (x - 160) * (.45 + j * .16);
        final by = 160 + (y - 160) * (.45 + j * .16);
        stroke(
          c,
          Path()
            ..moveTo(bx, by)
            ..lineTo(bx + (i < branches / 2 ? -19 : 19), by - 24),
          color,
          fan ? 3 : 6,
        );
        c.drawCircle(
          Offset(bx + (i < branches / 2 ? -19 : 19), by - 24),
          fan ? 2 : 4,
          Paint()
            ..color = fan ? const Color(0xffdc8bc5) : const Color(0xfff4e3d2),
        );
      }
    }
  }

  void _seahorse(Canvas c) {
    final body = Path()
      ..moveTo(157, 50)
      ..cubicTo(122, 70, 133, 98, 156, 111);
    stroke(c, body, const Color(0xffd9b477), 23);
    final tail = Path()
      ..moveTo(156, 111)
      ..cubicTo(183, 125, 179, 156, 150, 155)
      ..cubicTo(124, 155, 130, 128, 148, 131)
      ..cubicTo(161, 133, 156, 145, 145, 142);
    stroke(c, tail, const Color(0xffd9b477), 9);
    c.drawOval(
      const Rect.fromLTWH(144, 36, 37, 29),
      Paint()..color = const Color(0xffd9b477),
    );
    stroke(
      c,
      Path()
        ..moveTo(174, 49)
        ..lineTo(204, 56),
      const Color(0xffd9b477),
      11,
    );
    for (var i = 0; i < 6; i++) {
      stroke(
        c,
        Path()
          ..moveTo(140, 72 + i * 6)
          ..lineTo(159, 79 + i * 6),
        const Color(0xffa38862),
        1.5,
      );
      stroke(
        c,
        Path()
          ..moveTo(140, 53 + i * 6)
          ..lineTo(127 - (i % 2) * 4, 46 + i * 6),
        const Color(0xffd9b477),
        3,
      );
    }
    eye(c, const Offset(166, 46));
    c.drawOval(
      const Rect.fromLTWH(119, 78, 13, 28),
      Paint()..color = const Color(0xffc9ba96),
    );
    for (var i = 0; i < 8; i++) {
      c.drawCircle(
        Offset(148 + (i % 3) * 6, 70 + i * 5),
        1.7,
        Paint()..color = const Color(0xfff5e1b5),
      );
    }
  }

  @override
  bool shouldRepaint(_MarinePainter oldDelegate) =>
      oldDelegate.figure != figure;
}
