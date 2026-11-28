import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/member_avatar.dart';
import '../data/models/carpool_model.dart';
import '../presentation/widgets/carpool_pulse.dart';

class CarpoolCard extends StatelessWidget {
  const CarpoolCard({
    super.key,
    required this.post,
    required this.onReserve,
    this.enabled = true,
    this.onShowPassengers,
  });

  final CarpoolModel post;
  final VoidCallback onReserve;
  final bool enabled;
  final VoidCallback? onShowPassengers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = carpoolAccent(theme);
    final isFull = post.remainingSeats <= 0;
    final seatCount = post.remainingSeats;
    final note = post.note?.trim() ?? '';
    final departure = DateFormat(
      "dd/MM · HH'h'mm",
    ).format(post.departureTime.toLocal());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                MemberAvatar(
                  radius: 20,
                  url: post.authorAvatarUrl,
                  name: post.creatorName,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.creatorName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        post.ownedByCurrentUser ? 'Ton trajet' : 'Conducteur',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isFull
                      ? colors.errorContainer
                      : accent.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    isFull
                        ? 'Complet'
                        : seatCount == 1
                        ? '1 place restante'
                        : '$seatCount places restantes',
                    style: TextStyle(
                      color: isFull ? colors.onErrorContainer : accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (post.departureLocation.trim().isNotEmpty)
              _TripInfo(
                Icons.place_outlined,
                'Départ de ${post.departureLocation}',
              ),
            _TripInfo(Icons.schedule_outlined, departure),
            if (note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(note, style: TextStyle(color: colors.onSurfaceVariant)),
            ],
            if (!post.ownedByCurrentUser) ...[
              const SizedBox(height: 10),
              if (post.bookedByCurrentUser)
                OutlinedButton.icon(
                  onPressed: enabled ? onReserve : null,
                  icon: const Icon(Icons.close),
                  label: const Text('Annuler ma réservation'),
                )
              else
                FilledButton(
                  style: carpoolActionStyle(theme),
                  onPressed: enabled && !isFull ? onReserve : null,
                  child: const Text('Réserver ma place'),
                ),
            ],
            if (onShowPassengers != null)
              TextButton.icon(
                onPressed: onShowPassengers,
                icon: const Icon(Icons.people_outline, size: 18),
                label: const Text('Voir les passagers'),
              ),
          ],
        ),
      ),
    );
  }
}

class _TripInfo extends StatelessWidget {
  const _TripInfo(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
