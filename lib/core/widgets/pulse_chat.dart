import 'package:flutter/material.dart';
import '../theme/pulse_theme.dart';

class PulseChatComposer extends StatelessWidget {
  const PulseChatComposer({
    super.key,
    required this.controller,
    required this.enabled,
    required this.limit,
    required this.hint,
    required this.sendLabel,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool enabled;
  final int limit;
  final String hint, sendLabel;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              maxLength: limit,
              minLines: 1,
              maxLines: 4,
              buildCounter:
                  (
                    context, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => currentLength < limit - 100
                  ? null
                  : Text('$currentLength/$maxLength'),
              decoration: InputDecoration(
                hintText: hint,
                filled: true,
                fillColor: theme.scaffoldBackgroundColor,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: colors.outlineVariant),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: colors.outlineVariant),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final canSend = enabled && value.text.trim().isNotEmpty;
              return DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: canSend ? PulseTheme.gradient : null,
                  color: canSend ? null : theme.scaffoldBackgroundColor,
                ),
                child: IconButton(
                  tooltip: sendLabel,
                  onPressed: canSend ? onSend : null,
                  icon: const Icon(Icons.arrow_upward_rounded),
                  color: Colors.white,
                  disabledColor: colors.onSurfaceVariant,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class PulseChatDay extends StatelessWidget {
  const PulseChatDay({super.key, required this.date});
  final DateTime date;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          _dayLabel(date),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    if (DateUtils.isSameDay(date, now)) return 'Aujourd’hui';
    if (DateUtils.isSameDay(date, DateTime(now.year, now.month, now.day - 1))) {
      return 'Hier';
    }
    const months = [
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class PulseChatBubble extends StatelessWidget {
  const PulseChatBubble({
    super.key,
    required this.own,
    required this.author,
    required this.body,
    required this.date,
    this.action,
    this.authorAvatar,
  });
  final bool own;
  final String author, body;
  final DateTime? date;
  final Widget? action;
  final Widget? authorAvatar;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final time = date;
    const corner = Radius.circular(18);
    const tail = Radius.circular(4);
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
        ),
        decoration: BoxDecoration(
          color: own ? colors.primaryContainer : colors.surface,
          border: Border.all(
            color: own
                ? colors.primary.withValues(alpha: .32)
                : colors.outlineVariant,
          ),
          borderRadius: BorderRadius.only(
            topLeft: corner,
            topRight: corner,
            bottomLeft: own ? corner : tail,
            bottomRight: own ? tail : corner,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(13, 9, 12, 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!own || authorAvatar != null)
              Padding(
                padding: EdgeInsets.only(bottom: authorAvatar == null ? 0 : 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (authorAvatar != null) ...[
                      authorAvatar!,
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: Text(
                        author,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: own
                              ? colors.onPrimaryContainer
                              : colors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              body,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: own ? colors.onPrimaryContainer : colors.onSurface,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (time != null)
                  Text(
                    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: own
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                    ),
                  ),
                if (action != null) action!,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
