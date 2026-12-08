import 'package:flutter/material.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';

Color carpoolAccent(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xFF63DBC7)
    : const Color(0xFF00786B);

ButtonStyle carpoolActionStyle(ThemeData theme) => FilledButton.styleFrom(
  backgroundColor: carpoolAccent(theme),
  foregroundColor: theme.brightness == Brightness.dark
      ? Colors.black
      : Colors.white,
  minimumSize: const Size(0, 48),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
);

class CarpoolIntro extends StatelessWidget {
  const CarpoolIntro({
    super.key,
    required this.prefix,
    required this.accent,
    required this.description,
  });

  final String prefix;
  final String accent;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'COVOITURAGE',
          style: theme.textTheme.labelSmall?.copyWith(
            color: PulseTheme.headingGradient(theme.brightness).colors.last,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 6),
        PulseGradientHeading(prefix: prefix, accent: accent),
        const SizedBox(height: 6),
        Text(
          description,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class CarpoolEventCard extends StatelessWidget {
  const CarpoolEventCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.proposing = false,
  });

  final String title;
  final String subtitle;
  final bool proposing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = proposing ? carpoolAccent(theme) : colors.primary;
    return Card(
      margin: EdgeInsets.zero,
      color: Color.alphaBlend(accent.withValues(alpha: .14), colors.surface),
      child: ListTile(
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(Icons.directions_car_outlined, color: accent),
          ),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}
