import 'package:flutter/material.dart';

/// Original vector scene. The vest size and depth follow the exercise state.
class BuoyancyScene extends StatelessWidget {
  const BuoyancyScene({
    super.key,
    required this.depth,
    required this.volume,
    required this.reducedMotion,
    this.lungFraction,
    this.trend,
  });
  final double depth;
  final double volume;
  final bool reducedMotion;
  final double? lungFraction;
  final String? trend;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Plongeur virtuel dans la colonne d’eau',
    child: ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 226,
          child: LayoutBuilder(
            builder: (_, bounds) {
              final width = (bounds.maxWidth - 84).clamp(120.0, 245.0);
              return Stack(
                children: [
                  const Positioned.fill(
                    child: CustomPaint(painter: _WaterPainter()),
                  ),
                  AnimatedPositioned(
                    duration: reducedMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 450),
                    curve: Curves.easeInOut,
                    top: 16 + depth / 15 * (bounds.maxHeight - 38) - 36,
                    left: (bounds.maxWidth - width) / 2 + 6,
                    width: width,
                    height: 85,
                    child: TweenAnimationBuilder<double>(
                      duration: reducedMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 320),
                      tween: Tween(end: volume),
                      builder: (_, animatedVolume, _) => CustomPaint(
                        painter: _DiverPainter(animatedVolume, lungFraction),
                      ),
                    ),
                  ),
                  if (trend != null)
                    Positioned(
                      right: 12,
                      top: bounds.maxHeight / 2 - 20,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Color(0xB2102B40),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(switch (trend) {
                            'Monte' => Icons.north,
                            'Descend' => Icons.south,
                            _ => Icons.horizontal_rule,
                          }, color: const Color(0xff9affea)),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _WaterPainter extends CustomPainter {
  const _WaterPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff174b60), Color(0xff0a2439)],
        ).createShader(Offset.zero & size),
    );
    final light = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.52, -1.05),
        radius: 1.15,
        colors: [
          const Color(0xff73E4E2).withValues(alpha: .23),
          const Color(0x0073E4E2),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, light);
    final line = Paint()
      ..color = const Color(0x5577c5d3)
      ..strokeWidth = 1;
    for (final depth in [0, 5, 10, 15]) {
      final y = 16 + depth / 15 * (size.height - 38);
      for (double x = 42; x < size.width; x += 12) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + 5).clamp(0, size.width), y),
          line,
        );
      }
      final label = TextPainter(
        text: TextSpan(
          text: '$depth m',
          style: const TextStyle(color: Color(0xffd5eff0), fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(8, y - 6));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _WaterPainter oldDelegate) => false;
}

class _DiverPainter extends CustomPainter {
  const _DiverPainter(this.volume, this.lungFraction);
  final double volume;
  final double? lungFraction;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 95);
    final suit = Paint()
      ..color = const Color(0xff347287)
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(115, 45)
        ..lineTo(69, 60)
        ..lineTo(34, 48)
        ..moveTo(115, 52)
        ..lineTo(74, 76)
        ..lineTo(35, 65),
      suit,
    );
    final fins = Paint()..color = const Color(0xff62e1ce);
    canvas.drawPath(
      Path()
        ..moveTo(37, 43)
        ..lineTo(9, 31)
        ..lineTo(2, 46)
        ..lineTo(32, 55)
        ..close(),
      fins,
    );
    canvas.drawPath(
      Path()
        ..moveTo(37, 60)
        ..lineTo(8, 52)
        ..lineTo(3, 68)
        ..lineTo(34, 73)
        ..close(),
      fins,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(108, 11, 67, 20),
        const Radius.circular(9),
      ),
      Paint()..color = const Color(0xffb3d2d7),
    );
    final vestHeight = 17.0 + volume.clamp(0.0, 8.0) * 2;
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(137, 43),
        width: 79,
        height: vestHeight,
      ),
      Paint()..color = const Color(0xff62e1ce),
    );
    canvas.drawPath(
      Path()
        ..moveTo(152, 54)
        ..lineTo(180, 69)
        ..lineTo(211, 55),
      suit,
    );
    canvas.drawCircle(
      const Offset(189, 35),
      14,
      Paint()..color = const Color(0xffc29981),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(187, 27, 24, 13),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xff102b40),
    );
    if (lungFraction != null) {
      final lungs = Paint()..color = const Color(0xffffd184);
      final radius = 4 + lungFraction! * 3;
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(137, 38),
          width: 23,
          height: radius * 2,
        ),
        lungs,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(137, 50),
          width: 23,
          height: radius * 2,
        ),
        lungs,
      );
    }
    final hose = Paint()
      ..color = const Color(0xffb7e5df)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(198, 46)
        ..quadraticBezierTo(170, 69, 166, 35),
      hose,
    );
    canvas.drawCircle(const Offset(217, 20), 3, hose);
    canvas.drawCircle(const Offset(229, 7), 4, hose);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiverPainter oldDelegate) =>
      volume != oldDelegate.volume || lungFraction != oldDelegate.lungFraction;
}
