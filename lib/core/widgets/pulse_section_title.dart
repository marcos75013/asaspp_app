import 'package:flutter/material.dart';

class PulseSectionTitle extends StatelessWidget {
  const PulseSectionTitle(this.label, {super.key, this.action});

  final String label;
  final ({String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    final title = Semantics(
      header: true,
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
    final link = action;
    return Padding(
      padding: link == null
          ? const EdgeInsets.only(top: 24, bottom: 10)
          : const EdgeInsets.only(top: 14),
      child: link == null
          ? title
          : Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: link.onPressed,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(link.label),
                      const Icon(Icons.chevron_right, size: 16),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
