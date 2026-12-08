import 'package:flutter/material.dart';

import '../config/api_config.dart';

class MemberAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;
  final Gradient? fallbackGradient;
  const MemberAvatar({
    super.key,
    this.url,
    required this.name,
    this.radius = 24,
    this.fallbackGradient,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = url?.trim();
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word[0].toUpperCase())
        .join();
    final gradient = fallbackGradient;
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: gradient == null ? null : Colors.transparent,
      foregroundColor: gradient == null ? null : Colors.white,
      foregroundImage: imageUrl == null || imageUrl.isEmpty
          ? null
          : NetworkImage(const ApiConfig().resolveUrl(imageUrl)),
      onForegroundImageError: imageUrl == null || imageUrl.isEmpty
          ? null
          : (error, stack) {},
      child: initials.isEmpty
          ? const Icon(Icons.person_outline)
          : Text(
              initials,
              style: gradient == null
                  ? null
                  : const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
    );
    return gradient == null
        ? avatar
        : DecoratedBox(
            decoration: BoxDecoration(
              gradient: gradient,
              shape: BoxShape.circle,
            ),
            child: avatar,
          );
  }
}
