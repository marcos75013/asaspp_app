import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../context/data/models/mobile_association_model.dart';

class AssociationWelcomePage extends StatelessWidget {
  const AssociationWelcomePage({super.key, required this.association});

  final MobileAssociationModel association;

  static final _appearance = TweenSequence<double>([
    TweenSequenceItem(
      tween: CurveTween(curve: Curves.easeOutCubic),
      weight: 850,
    ),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 2000),
  ]);

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final logo = association.logoUrl?.trim();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final logoSize = (MediaQuery.sizeOf(context).shortestSide * 0.8)
        .clamp(0.0, 420.0)
        .toDouble();
    final fallback = Icon(
      Icons.groups_outlined,
      size: logoSize / 2,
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
                  ? const Duration(milliseconds: 2350)
                  : const Duration(milliseconds: 2850),
              onEnd: () => context.go('/home'),
              builder: (context, progress, child) {
                if (reduceMotion) return child!;
                final visibility = _appearance.transform(progress);
                return Opacity(
                  opacity: visibility,
                  child: Transform.scale(
                    scale: 0.85 + 0.15 * visibility,
                    child: child,
                  ),
                );
              },
              child: Semantics(
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: logoSize,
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
