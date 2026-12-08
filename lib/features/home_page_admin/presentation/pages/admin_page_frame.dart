import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/cubit/context_cubit.dart';

class AdminPageFrame extends StatelessWidget {
  const AdminPageFrame({super.key, this.actions, required this.body});

  final List<Widget>? actions;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final club = context
        .watch<ContextCubit?>()
        ?.state
        .context
        ?.currentAssociation;
    final pulse = PulseTheme.build(Theme.of(context).brightness);
    final dark = pulse.brightness == Brightness.dark;
    final violet = Color(dark ? 0xFFC69BFF : 0xFF6934B6);
    final colors = pulse.colorScheme.copyWith(
      primary: violet,
      onPrimary: dark ? const Color(0xFF271344) : Colors.white,
      primaryContainer: Color(dark ? 0xFF34264B : 0xFFF0E6FF),
      onPrimaryContainer: violet,
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final theme = pulse.copyWith(
      colorScheme: colors,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: violet, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: shape,
          backgroundColor: violet,
          foregroundColor: colors.onPrimary,
          textStyle: pulse.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: violet,
          backgroundColor: colors.surface,
          minimumSize: const Size(0, 48),
          shape: shape,
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
    );
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Espace administrateur',
          associationName: club?.associationName,
          logoUrl: club?.logoUrl,
          actions: actions,
        ),
        body: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 1.05,
                colors: [
                  Color.alphaBlend(
                    violet.withValues(alpha: dark ? .10 : .07),
                    theme.scaffoldBackgroundColor,
                  ),
                  theme.scaffoldBackgroundColor,
                ],
              ),
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: body,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminFormTitle extends StatelessWidget {
  const AdminFormTitle(this.prefix, this.accent, {super.key});
  final String prefix, accent;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: PulseGradientHeading(prefix: prefix, accent: accent),
  );
}

class AdminFormError extends StatelessWidget {
  const AdminFormError(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        liveRegion: true,
        child: Material(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            leading: Icon(Icons.error_outline, color: colors.onErrorContainer),
            title: Text(
              message,
              style: TextStyle(color: colors.onErrorContainer),
            ),
          ),
        ),
      ),
    );
  }
}
