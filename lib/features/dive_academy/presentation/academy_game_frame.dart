import 'package:flutter/material.dart';
import 'academy_activity_header.dart';

import '../../../core/theme/pulse_theme.dart';

class AcademyGameFrame extends StatelessWidget {
  const AcademyGameFrame({
    super.key,
    required this.title,
    required this.builder,
    this.actions = const [],
  });

  final String title;
  final WidgetBuilder builder;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final base = PulseTheme.build(brightness);
    final water = Color(dark ? 0xFF0A1D2B : 0xFFEAF7F8);
    final accent = Color(dark ? 0xFF63E4D2 : 0xFF00695F);
    final colors = base.colorScheme.copyWith(
      primary: accent,
      onPrimary: Color(dark ? 0xFF062E30 : 0xFFFFFFFF),
      surface: Color(dark ? 0xFF132D3F : 0xFFFFFFFF),
      outlineVariant: Color(dark ? 0xFF365966 : 0xFFBEDADD),
      primaryContainer: Color(dark ? 0xFF184655 : 0xFFCEEAE7),
      onPrimaryContainer: Color(dark ? 0xFFE0FFFA : 0xFF113E3F),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: colors.outlineVariant),
    );
    return Theme(
      data: base.copyWith(
        colorScheme: colors,
        cardTheme: CardThemeData(
          color: colors.surface,
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: shape,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: water,
        appBar: AcademyActivityHeader(
          title: title,
          backgroundColor: water,
          actions: actions,
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1, -1.2),
              radius: 1.4,
              colors: [Color(dark ? 0xFF174653 : 0xFFD8F4EF), water],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Builder(builder: builder),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AcademyGameIntro extends StatelessWidget {
  const AcademyGameIntro({
    super.key,
    required this.title,
    required this.description,
    this.level = 'N1–N2',
  });

  final String title;
  final String description;
  final String level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          level,
          style: TextStyle(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(description, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

class AcademyGameLesson extends StatelessWidget {
  const AcademyGameLesson({
    super.key,
    required this.title,
    required this.paragraphs,
  });

  final String title;
  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) => Card(
    child: ExpansionTile(
      leading: Icon(
        Icons.lightbulb_outline,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(title),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        for (final (index, paragraph) in paragraphs.indexed) ...[
          if (index > 0) const SizedBox(height: 8),
          Text(paragraph),
        ],
      ],
    ),
  );
}
