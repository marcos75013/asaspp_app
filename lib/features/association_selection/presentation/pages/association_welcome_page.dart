import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../context/data/models/mobile_association_model.dart';

class AssociationWelcomePage extends StatelessWidget {
  const AssociationWelcomePage({super.key, required this.association});

  final MobileAssociationModel association;

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final logo = association.logoUrl?.trim();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fallback = Icon(
      Icons.groups_outlined,
      size: 68,
      color: theme.colorScheme.primary,
    );
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: reduceMotion
                  ? const Duration(milliseconds: 350)
                  : const Duration(milliseconds: 850),
              curve: Curves.easeOutCubic,
              onEnd: () => context.go('/home'),
              builder: (context, progress, child) => reduceMotion
                  ? child!
                  : Opacity(
                      opacity: progress,
                      child: Transform.scale(
                        scale: 0.85 + 0.15 * progress,
                        child: child,
                      ),
                    ),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 132,
                      child: logo == null || logo.isEmpty
                          ? fallback
                          : Image.network(
                              const ApiConfig().resolveUrl(logo),
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => fallback,
                            ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      association.associationName,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
