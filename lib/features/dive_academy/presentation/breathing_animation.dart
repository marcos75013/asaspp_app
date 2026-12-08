import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'buoyancy_scene.dart';

/// Visual observation only. The cycle does not prescribe a breathing cadence.
class BreathingAnimation extends StatefulWidget {
  const BreathingAnimation({super.key});
  @override
  State<BreathingAnimation> createState() => _BreathingAnimationState();
}

class _BreathingAnimationState extends State<BreathingAnimation>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController cycle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );
  bool playing = true;
  bool foreground = true;
  bool reducedMotion = false;
  bool tickerEnabled = true;
  String? stillPhase;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reducedMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldPlay = playing && foreground && tickerEnabled && !reducedMotion;
    if (shouldPlay && !cycle.isAnimating) cycle.repeat();
    if (!shouldPlay && cycle.isAnimating) cycle.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    _syncAnimation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cycle.dispose();
    super.dispose();
  }

  void _still(String phase, double value) {
    setState(() {
      playing = false;
      stillPhase = phase;
      cycle.stop();
      cycle.value = value;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        label:
            'Cycle de respiration normale. À l’inspiration, les poumons augmentent de volume et la flottabilité augmente. À l’expiration, ils diminuent et la flottabilité diminue.',
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: cycle,
            builder: (_, _) {
              final fraction = (1 - math.cos(2 * math.pi * cycle.value)) / 2;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BuoyancyScene(
                    depth: 8.3 - .6 * fraction,
                    volume: 4,
                    reducedMotion: true,
                    lungFraction: fraction,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Ventilation illustrée',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(
                              value: fraction,
                              minHeight: 8,
                              color: const Color(0xFFD49A40),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (stillPhase == null)
                            Text(
                              cycle.value < .5
                                  ? 'Inspiration · le volume augmente'
                                  : 'Expiration · le volume diminue',
                            ),
                          const Text(
                            'Cycle respiratoire normal · gilet constant',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      if (stillPhase != null)
        Semantics(liveRegion: true, child: Text(stillPhase!)),
      const SizedBox(height: 8),
      const Text('Poumons en ambre · mouvement amplifié pour l’observation.'),
      if (reducedMotion)
        const Text(
          'Affichage fixe selon tes préférences d’accessibilité. Choisis une phase à observer.',
        ),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          if (!reducedMotion)
            TextButton.icon(
              onPressed: () => setState(() {
                playing = !playing;
                stillPhase = playing ? null : 'Animation en pause';
                _syncAnimation();
              }),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              label: Text(
                playing ? 'Pause de l’animation' : 'Relancer l’animation',
              ),
            ),
          if (!reducedMotion)
            TextButton(
              onPressed: () => setState(() {
                cycle.stop();
                cycle.value = 0;
                playing = true;
                stillPhase = null;
                _syncAnimation();
              }),
              child: const Text('Rejouer le cycle'),
            ),
          TextButton(
            onPressed: () => _still('Inspiration · arrêt sur image', .5),
            child: const Text('Voir l’inspiration'),
          ),
          TextButton(
            onPressed: () => _still('Expiration · arrêt sur image', 0),
            child: const Text('Voir l’expiration'),
          ),
        ],
      ),
    ],
  );
}
