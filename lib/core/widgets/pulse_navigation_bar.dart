import 'dart:math' as math;

import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../theme/pulse_theme.dart';

enum _Destination {
  home('Accueil', Icons.home_outlined, Color(0xFF00786B), Color(0xFF5FE1CA)),
  agenda(
    'Agenda',
    Icons.calendar_month_outlined,
    Color(0xFF0053D6),
    Color(0xFFA9C5FF),
  ),
  club('Club', Icons.groups_outlined, Color(0xFF6934B6), Color(0xFFC69BFF)),
  services(
    'Services',
    Icons.widgets_outlined,
    Color(0xFF414BB2),
    Color(0xFFAFAEFF),
  ),
  ads(
    'Annonces',
    Icons.storefront_outlined,
    Color(0xFF176A83),
    Color(0xFF86D8F1),
  );

  const _Destination(this.label, this.icon, this.lightAccent, this.darkAccent);

  final String label;
  final IconData icon;
  final Color lightAccent;
  final Color darkAccent;
}

class PulseNavigationBar extends StatelessWidget {
  const PulseNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.imageUrl,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final brightness = Theme.of(context).brightness;
    final theme = PulseTheme.build(brightness);
    final dark = brightness == Brightness.dark;
    final surface = theme.colorScheme.surface;
    final labelScale = MediaQuery.textScalerOf(context).scale(12);
    final height = 72.0 + math.max(0.0, labelScale - 12);

    // Reserve the space above the rail for the raised circle and its shadow.
    return ColoredBox(
      color: surface,
      child: SafeArea(
        top: false,
        // Safari can report a zero inset even with rounded screen corners.
        minimum: platform == TargetPlatform.iOS
            ? const EdgeInsets.fromLTRB(10, 0, 10, 20)
            : EdgeInsets.zero,
        child: ColoredBox(
          color: theme.scaffoldBackgroundColor,
          child: Padding(
            padding: const EdgeInsets.only(top: 28),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final circleWidth = math.min(
                  72.0,
                  width / _Destination.values.length,
                );
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        size: Size(width, MediaQuery.sizeOf(context).height),
                      ),
                      child: CircleNavBar(
                        height: height,
                        circleWidth: circleWidth,
                        activeIndex: selectedIndex,
                        tabDurationMillSec: 320,
                        iconDurationMillSec: 240,
                        iconCurve: Curves.easeOutCubic,
                        color: surface,
                        circleGradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white,
                            Color(0xFFE9F4FF),
                            Color(0xFFF0E7FF),
                          ],
                        ),
                        elevation: 6,
                        circleShadowColor: dark
                            ? Colors.black38
                            : const Color(0x335345A2),
                        activeIcons: [
                          for (final destination in _Destination.values)
                            Semantics(
                              label: destination.label,
                              selected: true,
                              excludeSemantics: true,
                              child: AssociationNavigationIcon(
                                imageUrl: imageUrl,
                                fallback: destination.icon,
                                fallbackColor: destination.lightAccent,
                              ),
                            ),
                        ],
                        inactiveIcons: [
                          for (final destination in _Destination.values)
                            Semantics(
                              label: destination.label,
                              button: true,
                              excludeSemantics: true,
                              child: SizedBox(
                                height: height,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    4,
                                    0,
                                    4,
                                    6,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Icon(
                                        destination.icon,
                                        size: 24,
                                        color: dark
                                            ? destination.darkAccent
                                            : destination.lightAccent,
                                      ),
                                      const SizedBox(height: 5),
                                      _label(destination, dark: dark),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                        onTap: (index) {
                          if (index != selectedIndex) onSelected(index);
                        },
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 6,
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: Row(
                            children: [
                              for (final destination in _Destination.values)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: destination.index == selectedIndex
                                        ? _label(
                                            destination,
                                            dark: dark,
                                            selected: true,
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(
    _Destination destination, {
    required bool dark,
    bool selected = false,
  }) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        destination.label,
        maxLines: 1,
        style: TextStyle(
          color: dark ? destination.darkAccent : destination.lightAccent,
          fontSize: selected ? 10 : 12,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
    );
  }
}

class AssociationNavigationIcon extends StatelessWidget {
  const AssociationNavigationIcon({
    super.key,
    this.imageUrl,
    required this.fallback,
    this.fallbackColor = PulseTheme.blue,
  });

  final String? imageUrl;
  final IconData fallback;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    final defaultIcon = Center(
      child: Icon(fallback, size: 34, color: fallbackColor),
    );
    final url = imageUrl?.trim();
    if (url == null || url.isEmpty) return defaultIcon;

    return ClipOval(
      child: Image.network(
        const ApiConfig().resolveUrl(url),
        fit: BoxFit.contain,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (frame == null) return defaultIcon;
          return Transform.scale(scale: 1.35, child: child);
        },
        errorBuilder: (_, _, _) => defaultIcon,
      ),
    );
  }
}
