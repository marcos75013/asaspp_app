import 'package:flutter/material.dart';

import '../theme/pulse_theme.dart';

class PulseGradientHeading extends StatelessWidget {
  const PulseGradientHeading({
    super.key,
    this.prefix = '',
    required this.accent,
    this.textAlign,
  });

  final String prefix;
  final String accent;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.headlineMedium?.copyWith(
      fontSize: 32,
      fontWeight: FontWeight.w800,
    );
    final gradient = PulseTheme.headingGradient(theme.brightness);
    final intro = prefix.isEmpty ? '' : '$prefix ';
    return Semantics(
      container: true,
      header: true,
      label: '$intro$accent',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          text: intro,
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: gradient.createShader,
                child: Text(
                  accent,
                  style: style?.copyWith(color: Colors.white),
                ),
              ),
            ),
          ],
        ),
        style: style,
        textAlign: textAlign,
      ),
    );
  }
}
