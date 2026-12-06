import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Idealised classroom observations, independent of the evaluated answers.
class PhysicsReading {
  static double result(String kind, double value) {
    if (!value.isFinite || value < 1 || value > 4) {
      throw ArgumentError('Paramètre hors expérience');
    }
    return switch (kind) {
      'boyle' => 6 / value,
      'archimedes' => 10 * value,
      'dalton' => .21 * value,
      'henry' => value,
      _ => throw ArgumentError('Expérience inconnue'),
    };
  }
}

class PhysicsExperiment extends StatefulWidget {
  const PhysicsExperiment({super.key, required this.kind});
  final String kind;
  @override
  State<PhysicsExperiment> createState() => _PhysicsExperimentState();
}

class _PhysicsExperimentState extends State<PhysicsExperiment> {
  double value = 1;
  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final result = PhysicsReading.result(kind, value);
    final (title, input, output, hypothesis) = switch (kind) {
      'boyle' => (
        'Boyle-Mariotte',
        'Pression absolue (bar)',
        'Volume (L)',
        'Gaz fermé : 6 L à 1 bar. Température et quantité de gaz constantes. P × V = 6 bar·L.',
      ),
      'archimedes' => (
        'Archimède',
        'Volume déplacé (L)',
        'Poussée (N)',
        'Eau douce : ρ = 1000 kg/m³ ; g arrondi à 10 m/s². Objet immergé, poids fixe : 25 N. F = ρ × g × V.',
      ),
      'dalton' => (
        'Dalton',
        'Pression absolue (bar)',
        'Pression partielle (bar)',
        'Mélange idéal, fraction fixe : 21 % = 0,21. Pression partielle = fraction × pression absolue.',
      ),
      _ => (
        'Henry',
        'Pression partielle (bar)',
        'Concentration relative',
        'À température constante, à l’équilibre seulement. Constante fictive k = 1 unité relative/bar. C = k × pression partielle. Aucune durée simulée.',
      ),
    };
    String number(double n) => n.toStringAsFixed(2).replaceAll('.', ',');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(hypothesis),
            const SizedBox(height: 12),
            Semantics(
              image: true,
              label:
                  '$title : $input ${number(value)} ; $output ${number(result)}',
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 160,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 1, end: value),
                    duration:
                        MediaQuery.of(context).disableAnimations ||
                            MediaQuery.of(context).accessibleNavigation
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    builder: (context, displayed, _) =>
                        CustomPaint(painter: _Lab(kind, displayed)),
                  ),
                ),
              ),
            ),
            Text(
              '$input : ${number(value)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Slider(
              value: value,
              min: 1,
              max: 4,
              divisions: 30,
              label: number(value),
              semanticFormatterCallback: (v) => '${number(v)} $input',
              onChanged: (v) => setState(() => value = v),
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: value <= 1
                      ? null
                      : () => setState(() => value = (value - .1).clamp(1, 4)),
                  child: const Text('−0,1'),
                ),
                OutlinedButton(
                  onPressed: value >= 4
                      ? null
                      : () => setState(() => value = (value + .1).clamp(1, 4)),
                  child: const Text('+0,1'),
                ),
                TextButton(
                  onPressed: () => setState(() => value = 1),
                  child: const Text('Réinitialiser'),
                ),
              ],
            ),
            Text(
              '$output : ${number(result)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (kind == 'archimedes')
              Text(
                (result - 25).abs() < .01
                    ? 'Poussée = poids : équilibre du modèle.'
                    : result > 25
                    ? 'Poussée > poids : tendance à monter.'
                    : 'Poussée < poids : tendance à descendre.',
              ),
            const SizedBox(height: 8),
            const Text(
              'Explore le modèle, puis réponds à la question ci-dessous.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Lab extends CustomPainter {
  _Lab(this.kind, this.value);
  final String kind;
  final double value;
  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xff164c5e), Color(0xff0b2637)],
        ).createShader(Offset.zero & s),
    );
    void label(String t, Offset p) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: const TextStyle(color: Color(0xffe8f4f6), fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, p - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }

    final teal = Paint()..color = const Color(0xff62e1ce);
    if (kind == 'boyle') {
      final grid = Paint()..color = const Color(0x779ECBD5);
      for (final y in [28.0, 82.0, 124.0]) {
        for (double x = 10; x < s.width - 12; x += 11) {
          c.drawLine(Offset(x, y), Offset(x + 5, y), grid);
        }
      }
      final left = Offset(s.width * .25, 57);
      final right = Offset(s.width * .75, 96);
      c.drawCircle(left, 31, teal);
      c.drawCircle(right, 31 * math.pow(1 / value, 1 / 3).toDouble(), teal);
      label('État de départ · 6 L', Offset(s.width * .25, 105));
      label(
        '${value.toStringAsFixed(1).replaceAll('.', ',')} bar',
        Offset(s.width * .75, 140),
      );
    } else if (kind == 'archimedes') {
      const y = 85.0;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(s.width / 2, y),
            width: 42 + value * 8,
            height: 26 + value * 5,
          ),
          const Radius.circular(8),
        ),
        teal,
      );
      final p = Paint()
        ..color = const Color(0xffffd184)
        ..strokeWidth = 4;
      c.drawLine(Offset(30, 120), Offset(30, 120 - 20 * value), p);
      c.drawLine(Offset(30, 120 - 20 * value), Offset(24, 128 - 20 * value), p);
      c.drawLine(Offset(30, 120 - 20 * value), Offset(36, 128 - 20 * value), p);
      label('↑ Poussée', Offset(s.width * .25, 140));
      label('Poids : 25 N', Offset(s.width * .72, 140));
    } else {
      c.drawRect(
        Rect.fromLTWH(25, 35, s.width - 50, 60),
        Paint()..color = const Color(0xff315062),
      );
      c.drawRect(Rect.fromLTWH(25, 35, (s.width - 50) * value / 4, 60), teal);
      label(
        kind == 'dalton'
            ? 'Fraction fixe : 21 %'
            : 'Équilibre idéal · unités relatives',
        Offset(s.width / 2, 125),
      );
    }
  }

  @override
  bool shouldRepaint(_Lab old) => old.kind != kind || old.value != value;
}
