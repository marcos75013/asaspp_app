import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/pulse_theme.dart';

class QuizScoreRing extends StatelessWidget {
  final int score;
  final Color track;
  final Color accent;

  const QuizScoreRing({
    super.key,
    required this.score,
    required this.track,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _RingPainter(score, track, accent));
}

class _RingPainter extends CustomPainter {
  final int score;
  final Color track;
  final Color accent;

  const _RingPainter(this.score, this.track, this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    const width = 10.0;
    final circle = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - width) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = track;
    canvas.drawOval(circle, paint);
    if (score <= 0) return;
    final sweep = 2 * math.pi * score.clamp(0, 100) / 100;
    paint.shader = SweepGradient(
      endAngle: sweep,
      colors: [accent, PulseTheme.blue, PulseTheme.purple],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(circle);
    if (score >= 100) {
      canvas.drawOval(circle, paint);
    } else {
      canvas.drawArc(circle, -math.pi / 2, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      score != old.score || track != old.track || accent != old.accent;
}
