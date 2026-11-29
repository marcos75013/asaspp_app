import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/member_avatar.dart';
import '../data/models/carpool_model.dart';
import '../data/models/carpool_passenger.dart';
import '../presentation/widgets/carpool_pulse.dart';

class CarpoolCard extends StatelessWidget {
  const CarpoolCard({
    super.key,
    required this.post,
    required this.onReserve,
    this.enabled = true,
    required this.loadPassengers,
    this.onDelete,
    this.deleting = false,
    this.deleteError,
  });

  final CarpoolModel post;
  final VoidCallback onReserve;
  final bool enabled;
  final Future<List<CarpoolPassenger>> Function(int) loadPassengers;
  final VoidCallback? onDelete;
  final bool deleting;
  final String? deleteError;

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
            const Divider(height: 24),
            Text(
              'Passagers',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            if (post.passengers != null)
              _PassengerNames(post.passengers!)
            else if (post.remainingSeats == post.totalSeats)
              const _PassengerNames([])
            else
              _LoadPassengers(postId: post.id, load: loadPassengers),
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
            if (post.ownedByCurrentUser) ...[
              if (deleteError != null)
                Text(deleteError!, style: TextStyle(color: colors.error)),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: colors.error),
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                label: Text(deleting ? 'Suppression…' : 'Supprimer mon trajet'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PassengerNames extends StatelessWidget {
  const _PassengerNames(this.passengers);
  final List<CarpoolPassenger> passengers;

  @override
  Widget build(BuildContext context) {
    if (passengers.isEmpty) {
      return Text(
        'Aucune réservation pour le moment.',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return Column(
      children: [
        for (final passenger in passengers)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                MemberAvatar(
                  radius: 15,
                  url: passenger.avatarUrl,
                  name: passenger.name,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(passenger.name)),
              ],
            ),
          ),
      ],
    );
  }
}

// Older responses omit the roster; load only visible, occupied cards in that case.
class _LoadPassengers extends StatefulWidget {
  const _LoadPassengers({required this.postId, required this.load});
  final int postId;
  final Future<List<CarpoolPassenger>> Function(int) load;

  @override
  State<_LoadPassengers> createState() => _LoadPassengersState();
}

class _LoadPassengersState extends State<_LoadPassengers> {
  late Future<List<CarpoolPassenger>> _roster = widget.load(widget.postId);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<CarpoolPassenger>>(
    future: _roster,
    builder: (context, state) {
      if (state.hasError) {
        return TextButton.icon(
          onPressed: () => setState(() => _roster = widget.load(widget.postId)),
          icon: const Icon(Icons.refresh),
          label: const Text('Passagers indisponibles. Réessayer'),
        );
      }
      if (state.data == null) {
        return const LinearProgressIndicator(
          semanticsLabel: 'Chargement des passagers',
        );
      }
      return _PassengerNames(state.data!);
    },
  );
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
