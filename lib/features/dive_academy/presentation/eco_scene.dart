import 'package:flutter/material.dart';

class EcoScene extends StatelessWidget {
  const EcoScene({super.key, required this.scene, required this.description});
  final String scene;
  final String description;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: description,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: CustomPaint(painter: _EcoPainter(scene)),
      ),
    ),
  );
}

class _EcoPainter extends CustomPainter {
  const _EcoPainter(this.scene);
  final String scene;
  static const teal = Color(0xff6ee4c7);
  static const ink = Color(0xff113245);

  void line(Canvas canvas, Offset a, Offset b, Color color, double width) {
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void diver(Canvas c, Offset origin) {
    c.save();
    c.translate(origin.dx, origin.dy);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(25, -12, 45, 17),
        const Radius.circular(7),
      ),
      Paint()..color = const Color(0xffb3c2c7),
    );
    line(
      c,
      const Offset(30, 12),
      const Offset(76, 12),
      const Color(0xff3c89a2),
      20,
    );
    c.drawCircle(
      const Offset(87, 8),
      12,
      Paint()..color = const Color(0xffdfb79c),
    );
    c.drawRect(const Rect.fromLTWH(85, 1, 16, 9), Paint()..color = teal);
    line(
      c,
      const Offset(72, 20),
      const Offset(89, 33),
      const Color(0xff3c89a2),
      7,
    );
    line(
      c,
      const Offset(89, 33),
      const Offset(108, 30),
      const Color(0xff3c89a2),
      7,
    );
    line(
      c,
      const Offset(31, 15),
      const Offset(7, 28),
      const Color(0xff3c89a2),
      10,
    );
    line(
      c,
      const Offset(7, 28),
      const Offset(-15, 22),
      const Color(0xff3c89a2),
      10,
    );
    line(
      c,
      const Offset(31, 9),
      const Offset(4, 4),
      const Color(0xff3c89a2),
      10,
    );
    line(
      c,
      const Offset(4, 4),
      const Offset(-20, 10),
      const Color(0xff3c89a2),
      10,
    );
    line(c, const Offset(-15, 22), const Offset(-33, 23), teal, 7);
    line(c, const Offset(-20, 10), const Offset(-39, 9), teal, 7);
    final bubble = Paint()
      ..color = const Color(0xffbce9e9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    c.drawCircle(const Offset(108, -7), 3, bubble);
    c.drawCircle(const Offset(117, -18), 4, bubble);
    c.restore();
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 320, size.height / 180);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 320, 180),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff18556a), Color(0xff091f31)],
        ).createShader(const Rect.fromLTWH(0, 0, 320, 180)),
    );
    final surface = Path()
      ..moveTo(0, 18)
      ..cubicTo(94, 29, 208, 6, 320, 17);
    c.drawPath(
      surface,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x998adbd9),
    );
    final seabed = Path()
      ..moveTo(0, 151)
      ..quadraticBezierTo(80, 140, 165, 155)
      ..quadraticBezierTo(250, 142, 320, 151)
      ..lineTo(320, 180)
      ..lineTo(0, 180)
      ..close();
    c.drawPath(seabed, Paint()..color = const Color(0xff476368));
    switch (scene) {
      case 'observer':
        diver(c, const Offset(55, 57));
        for (var i = 0; i < 5; i++) {
          final top = Offset(222 + i * 17.0, 66 + (i - 2).abs() * 12.0);
          line(c, const Offset(260, 157), top, const Color(0xffbf79bb), 5);
          line(
            c,
            Offset((260 + top.dx) / 2, (157 + top.dy) / 2),
            Offset(top.dx + (i < 2 ? -15 : 15), top.dy + 8),
            const Color(0xffbf79bb),
            3,
          );
        }
        break;
      case 'materiel':
        // A console next to a gilet, shown before it is attached.
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(80, 28, 105, 126),
            const Radius.circular(26),
          ),
          Paint()..color = ink,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(118, 22, 30, 119),
            const Radius.circular(12),
          ),
          Paint()..color = const Color(0xffbcc7ca),
        );
        final hose = Path()
          ..moveTo(157, 43)
          ..cubicTo(242, 48, 198, 98, 237, 111);
        c.drawPath(
          hose,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xffc7dce0)
            ..strokeWidth = 5,
        );
        c.drawCircle(
          const Offset(244, 128),
          18,
          Paint()..color = const Color(0xffd0dedb),
        );
        c.drawCircle(const Offset(244, 128), 13, Paint()..color = ink);
        line(c, const Offset(244, 128), const Offset(250, 119), teal, 2);
        break;
      case 'flottabilite':
        diver(c, const Offset(65, 65));
        for (var i = 0; i < 6; i++) {
          final root = 200 + i * 13.0;
          line(
            c,
            Offset(root, 156),
            Offset(root - 10, 116 + (i % 2) * 10.0),
            const Color(0xff64ab79),
            4,
          );
        }
        for (var i = 0; i < 7; i++) {
          c.drawCircle(
            Offset(20 + i * 20.0, 135 + (i % 2) * 6.0),
            2,
            Paint()..color = const Color(0xffcbb791),
          );
        }
        break;
      case 'faune':
        diver(c, const Offset(24, 56));
        final rock = Path()
          ..moveTo(202, 160)
          ..lineTo(196, 102)
          ..quadraticBezierTo(250, 64, 302, 104)
          ..lineTo(312, 160)
          ..close();
        c.drawPath(rock, Paint()..color = const Color(0xff65817c));
        c.drawOval(const Rect.fromLTWH(218, 104, 72, 48), Paint()..color = ink);
        c.drawOval(
          const Rect.fromLTWH(232, 117, 43, 20),
          Paint()..color = const Color(0xffd3aa6b),
        );
        c.drawCircle(const Offset(266, 124), 2, Paint()..color = ink);
        c.drawPath(
          Path()
            ..moveTo(236, 126)
            ..lineTo(224, 116)
            ..lineTo(224, 139)
            ..close(),
          Paint()..color = const Color(0xffd3aa6b),
        );
        break;
      case 'dechets':
        diver(c, const Offset(51, 62));
        final bag = Path()
          ..moveTo(220, 119)
          ..lineTo(251, 114)
          ..lineTo(264, 149)
          ..lineTo(224, 151)
          ..close();
        c.drawPath(bag, Paint()..color = const Color(0xffd1caae));
        line(
          c,
          const Offset(225, 118),
          const Offset(229, 105),
          const Color(0xffd1caae),
          4,
        );
        line(
          c,
          const Offset(245, 115),
          const Offset(243, 104),
          const Color(0xffd1caae),
          4,
        );
        break;
      case 'epave':
        diver(c, const Offset(34, 45));
        final hull = Path()
          ..moveTo(126, 127)
          ..lineTo(284, 107)
          ..lineTo(272, 158)
          ..lineTo(149, 164)
          ..close();
        c.drawPath(hull, Paint()..color = const Color(0xff966f5b));
        line(
          c,
          const Offset(178, 124),
          const Offset(174, 77),
          const Color(0xffb7957a),
          5,
        );
        for (var i = 0; i < 4; i++) {
          c.drawCircle(
            Offset(158 + i * 29.0, 142 - i * 3.0),
            6,
            Paint()..color = ink,
          );
        }
        c.drawOval(
          const Rect.fromLTWH(101, 148, 15, 12),
          Paint()..color = const Color(0xffc2ab80),
        );
        break;
      case 'photo':
        diver(c, const Offset(45, 54));
        for (var i = 0; i < 6; i++) {
          final x = 206 + i * 16.0;
          line(
            c,
            Offset(x, 160),
            Offset(x - 13, 105 + (i.isOdd ? 18 : 0)),
            const Color(0xff66ac80),
            5,
          );
        }
        final seahorse = Path()
          ..moveTo(248, 106)
          ..quadraticBezierTo(236, 113, 249, 124)
          ..cubicTo(263, 140, 230, 150, 233, 131)
          ..quadraticBezierTo(235, 125, 241, 130);
        c.drawPath(
          seahorse,
          Paint()
            ..color = const Color(0xfff0bd85)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 6,
        );
        c.drawCircle(
          const Offset(249, 101),
          7,
          Paint()..color = const Color(0xfff0bd85),
        );
        line(
          c,
          const Offset(252, 102),
          const Offset(265, 105),
          const Color(0xfff0bd85),
          4,
        );
        break;
      case 'sediments':
        diver(c, const Offset(34, 52));
        for (var i = 0; i < 18; i++) {
          c.drawCircle(
            Offset(180 + (i * 43) % 103, 113 + (i * 19) % 39),
            2 + i % 4,
            Paint()..color = const Color(0x66D9B995),
          );
        }
        break;
      case 'galet':
        diver(c, const Offset(42, 59));
        c.drawOval(
          const Rect.fromLTWH(213, 122, 67, 25),
          Paint()..color = const Color(0xff849795),
        );
        for (var i = 0; i < 5; i++) {
          line(
            c,
            Offset(241 + i * 3, 144),
            Offset(231 + i * 9, 154),
            const Color(0xffe399a8),
            3,
          );
        }
        break;
      case 'nourrissage':
        diver(c, const Offset(30, 65));
        for (final (x, y) in [(198.0, 77.0), (248.0, 115.0), (276.0, 62.0)]) {
          c.drawOval(
            Rect.fromCenter(center: Offset(x, y), width: 35, height: 15),
            Paint()..color = const Color(0xfff0bd85),
          );
          c.drawPath(
            Path()
              ..moveTo(x - 10, y)
              ..lineTo(x - 26, y - 10)
              ..lineTo(x - 26, y + 10)
              ..close(),
            Paint()..color = const Color(0xfff0bd85),
          );
          c.drawCircle(Offset(x + 10, y - 2), 2, Paint()..color = ink);
        }
        break;
      case 'equipement-photo':
        final camera = RRect.fromRectAndRadius(
          const Rect.fromLTWH(79, 45, 137, 65),
          const Radius.circular(12),
        );
        c.drawRRect(camera, Paint()..color = const Color(0xff93adba));
        c.drawCircle(const Offset(150, 78), 26, Paint()..color = ink);
        c.drawCircle(
          const Offset(150, 78),
          16,
          Paint()..color = const Color(0xff4b8aa3),
        );
        final strap = Path()
          ..moveTo(202, 106)
          ..cubicTo(270, 147, 136, 176, 175, 109);
        c.drawPath(
          strap,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = const Color(0xfff0bd85),
        );
        break;
      case 'zone':
        c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(58, 30, 204, 120),
            const Radius.circular(14),
          ),
          Paint()..color = const Color(0xffd3ddc6),
        );
        final land = Path()
          ..moveTo(58, 30)
          ..lineTo(120, 30)
          ..lineTo(139, 70)
          ..lineTo(113, 102)
          ..lineTo(132, 150)
          ..lineTo(58, 150)
          ..close();
        c.drawPath(land, Paint()..color = const Color(0xff75956b));
        c.drawCircle(
          const Offset(195, 83),
          30,
          Paint()
            ..color = const Color(0xff3b8f91)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        line(
          c,
          const Offset(180, 113),
          const Offset(210, 53),
          const Color(0xff3b8f91),
          2,
        );
        c.drawCircle(const Offset(181, 78), 4, Paint()..color = ink);
        c.drawCircle(const Offset(215, 106), 4, Paint()..color = ink);
        break;
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_EcoPainter oldDelegate) => oldDelegate.scene != scene;
}
