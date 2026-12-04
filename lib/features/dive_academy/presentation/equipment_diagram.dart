import 'package:flutter/material.dart';

/// Original schematic of the exercise rig, with shared hit positions for both games.
class EquipmentDiagram extends StatelessWidget {
  const EquipmentDiagram({super.key, required this.ids, required this.marker});
  final List<String> ids;
  final Widget Function(String id) marker;

  static const _positions = {
    'valve': Offset(.51, .16),
    'strap': Offset(.65, .49),
    'gauge': Offset(.18, .72),
    'inflator': Offset(.78, .35),
    'computer': Offset(.84, .74),
    'cradle': Offset(.52, .81),
  };

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: AspectRatio(
      aspectRatio: 1.65,
      child: LayoutBuilder(
        builder: (context, bounds) {
          return Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _RigPainter())),
              for (final id in ids)
                Positioned(
                  left: bounds.maxWidth * _positions[id]!.dx - 24,
                  top: bounds.maxHeight * _positions[id]!.dy - 24,
                  width: 48,
                  height: 48,
                  child: marker(id),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _RigPainter extends CustomPainter {
  const _RigPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff102636), Color(0xff173e4b)],
        ).createShader(rect),
    );
    canvas.save();
    canvas.scale(size.width / 360, size.height / 220);
    final grid = Paint()
      ..color = const Color(0x224fbebc)
      ..strokeWidth = 1;
    for (var x = 20.0; x < 360; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, 220), grid);
    }
    for (var y = 20.0; y < 220; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(360, y), grid);
    }
    final vest = Path()
      ..moveTo(173, 53)
      ..cubicTo(145, 44, 131, 53, 117, 90)
      ..lineTo(102, 150)
      ..quadraticBezierTo(98, 182, 136, 186)
      ..lineTo(228, 186)
      ..quadraticBezierTo(258, 184, 255, 151)
      ..lineTo(243, 89)
      ..cubicTo(232, 59, 218, 48, 199, 53)
      ..close();
    canvas.drawPath(vest, Paint()..color = const Color(0xff245569));
    canvas.drawPath(
      vest,
      Paint()
        ..color = const Color(0xff72a2b1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    const tank = Rect.fromLTWH(151, 37, 70, 155);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tank, const Radius.circular(28)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff476476), Color(0xffbad4d7), Color(0xff668591)],
        ).createShader(tank),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(171, 23, 32, 23),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xffa5bcc6),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(143, 101, 87, 16),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xff162e3e),
    );
    final hose = Paint()
      ..color = const Color(0xffb0cbd0)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(176, 31)
        ..cubicTo(73, 20, 118, 144, 64, 154),
      hose,
    );
    canvas.drawPath(
      Path()
        ..moveTo(196, 32)
        ..cubicTo(257, 29, 248, 86, 280, 80),
      hose,
    );
    canvas.drawCircle(
      const Offset(64, 160),
      18,
      Paint()..color = const Color(0xff6ba5ae),
    );
    canvas.drawCircle(
      const Offset(64, 160),
      14,
      Paint()..color = const Color(0xff1a3345),
    );
    canvas.drawLine(const Offset(64, 160), const Offset(58, 153), hose);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(289, 151, 27, 21),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xff6a8796),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RigPainter oldDelegate) => false;
}
