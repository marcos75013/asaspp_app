import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/academy_game_api.dart';

/// Original schematic chart. Coordinates are arbitrary, north is always up.
class OrientationScene extends StatelessWidget {
  const OrientationScene({
    super.key,
    required this.points,
    required this.leg,
    required this.heading,
  });
  final List<Json> points;
  final Json leg;
  final int heading;
  @override
  Widget build(BuildContext context) {
    final coordinates = points
        .map(
          (point) =>
              '${point['label']} : colonne ${point['x']}, ligne ${point['y']}',
        )
        .join('. ');
    final from = points.firstWhere(
      (point) => point['id'] == leg['from'],
    )['label'];
    final to = points.firstWhere((point) => point['id'] == leg['to'])['label'];
    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return Column(
      children: [
        Semantics(
          label: 'Carte, nord en haut. $coordinates. Étape de $from vers $to.',
          image: true,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 200,
              width: double.infinity,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(leg['id']),
                tween: Tween(begin: 0, end: 1),
                duration: reducedMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 350),
                builder: (_, progress, _) =>
                    CustomPaint(painter: _Chart(points, leg, progress)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Semantics(
            label:
                'Compas fixe, nord en haut. Flèche de cap choisi : $heading degrés.',
            image: true,
            child: SizedBox(
              height: 180,
              width: double.infinity,
              child: Center(
                child: CustomPaint(
                  size: const Size.square(180),
                  painter: _Compass(
                    heading,
                    Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

void _label(
  Canvas canvas,
  String text,
  Offset position,
  Color color, {
  double size = 13,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w600,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(
    canvas,
    position - Offset(painter.width / 2, painter.height / 2),
  );
  painter.dispose();
}

class _Chart extends CustomPainter {
  _Chart(this.points, this.leg, this.progress);
  final double progress;
  final List<Json> points;
  final Json leg;
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff164c5e), Color(0xff0b2637)],
        ).createShader(Offset.zero & s),
    );
    for (var i = 0; i < 5; i++) {
      final path = Path()..moveTo(0, 100 + i * 18);
      path.cubicTo(
        s.width * .3,
        40 + i * 18,
        s.width * .5,
        210 + i * 10,
        s.width,
        100 + i * 18,
      );
      c.drawPath(
        path,
        Paint()
          ..color = const Color(0xff477d87)
          ..style = PaintingStyle.stroke,
      );
    }
    final extent = math.min(s.width, s.height) - 64;
    Offset at(Json p) => Offset(
      (s.width - extent) / 2 + (p['x'] as num) / 100 * extent,
      (s.height - extent) / 2 + (p['y'] as num) / 100 * extent,
    );
    final start = at(points.firstWhere((p) => p['id'] == leg['from']));
    final end = at(points.firstWhere((p) => p['id'] == leg['to']));
    final vector = end - start;
    final unit = vector / vector.distance;
    final ink = Paint()
      ..color = const Color(0xff62e1ce)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    final drawn = vector.distance * progress;
    for (double offset = 0; offset < drawn; offset += 11) {
      c.drawLine(
        start + unit * offset,
        start + unit * math.min(offset + 5, drawn),
        ink,
      );
    }
    for (final p in points) {
      final current = p['id'] == leg['from'] || p['id'] == leg['to'];
      c.drawCircle(
        at(p),
        current ? 7 : 5,
        Paint()
          ..color = current ? const Color(0xffffd184) : const Color(0xff9ec2c9),
      );
      _label(
        c,
        p['label'],
        at(p) + const Offset(0, 17),
        const Color(0xffe8f4f6),
      );
    }
    _label(c, 'N ↑', Offset(s.width - 27, 17), const Color(0xffe8f4f6));
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.leg != leg || old.points != points || old.progress != progress;
}

class _Compass extends CustomPainter {
  _Compass(this.heading, this.textColor);
  final Color textColor;
  final int heading;
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    final radius = s.width * .37;
    c.drawCircle(center, radius, Paint()..color = const Color(0xff132f42));
    c.drawCircle(
      center,
      radius * .77,
      Paint()
        ..color = const Color(0xff406576)
        ..style = PaintingStyle.stroke,
    );
    c.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xff6598a7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < 360; i += 15) {
      final a = i * math.pi / 180;
      c.drawLine(
        center + Offset(math.sin(a), -math.cos(a)) * (radius - 6),
        center + Offset(math.sin(a), -math.cos(a)) * radius,
        Paint()..color = const Color(0xffC6E0E7),
      );
    }
    for (final d in const [('N', 0), ('E', 90), ('S', 180), ('O', 270)]) {
      final a = d.$2 * math.pi / 180;
      _label(
        c,
        d.$1,
        center + Offset(math.sin(a), -math.cos(a)) * (radius + 17),
        textColor,
      );
    }
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(heading * math.pi / 180);
    c.drawPath(
      Path()
        ..moveTo(0, -radius + 12)
        ..lineTo(9, 8)
        ..lineTo(0, 0)
        ..lineTo(-9, 8)
        ..close(),
      Paint()..color = const Color(0xff62e1ce),
    );
    c.drawPath(
      Path()
        ..moveTo(0, radius - 12)
        ..lineTo(9, -8)
        ..lineTo(0, 0)
        ..lineTo(-9, -8)
        ..close(),
      Paint()..color = const Color(0xffffd184),
    );
    c.restore();
    c.drawCircle(center, 4, Paint()..color = const Color(0xffe8f4f6));
  }

  @override
  bool shouldRepaint(_Compass old) =>
      old.heading != heading || old.textColor != textColor;
}
