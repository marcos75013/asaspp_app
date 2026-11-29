import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../events/presentation/pages/training_detail_page.dart';
import '../../../forum/presentation/forum_page.dart';
import '../../../home/presentation/pages/club_message_card.dart';
import '../../data/club_alert.dart';
import '../cubit/club_alerts_cubit.dart';
import '../widgets/club_alerts_scope.dart';
import '../widgets/talk_push_tile.dart';

class ClubAlertsAction extends StatelessWidget {
  const ClubAlertsAction({super.key, this.alerts});
  final ClubAlertsCubit? alerts;

  @override
  Widget build(BuildContext context) {
    final cubit = alerts ?? ClubAlertsScope.of(context);
    if (cubit == null || cubit.available.isEmpty) {
      return const SizedBox.shrink();
    }
    final association =
        context.read<ContextCubit?>()?.state.context?.currentAssociation ??
        cubit.association;
    return BlocBuilder<ClubAlertsCubit, ClubAlertsState>(
      bloc: cubit,
      builder: (context, state) {
        final count = state.unreadCount;
        return IconButton(
          tooltip: count == 0 ? 'Notifications' : 'Notifications ($count)',
          style: IconButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            minimumSize: const Size.square(44),
          ),
          icon: Badge.count(
            count: count,
            isLabelVisible: count > 0,
            child: const Icon(Icons.notifications_outlined),
          ),
          onPressed: () {
            if (!state.loading) cubit.refresh();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => BlocProvider.value(
                  value: cubit,
                  child: ClubAlertsPage(association: association),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class ClubAlertPreferencesPage extends StatelessWidget {
  const ClubAlertPreferencesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<ClubAlertsCubit>();
    final state = cubit.state;
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: const PulsePageHeader(title: 'Notifications'),
        body: SafeArea(
          child: ListView(
            padding: PulseTheme.pagePadding,
            children: [
              Text(
                'Choisis les nouvelles alertes à afficher dans la cloche. '
                'Ces réglages sont conservés sur cet appareil pour ce club.',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              if (!state.ready && !state.storageFailed)
                const Center(child: CircularProgressIndicator()),
              if (state.storageFailed)
                ListTile(
                  title: const Text('Impossible de mémoriser les réglages.'),
                  trailing: TextButton(
                    onPressed: cubit.retry,
                    child: const Text('Réessayer'),
                  ),
                ),
              if (state.ready && cubit.available.isEmpty)
                const Text(
                  'Aucune catégorie d’alertes disponible pour ce club.',
                ),
              if (state.ready)
                for (final category in cubit.available)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile(
                      secondary: Icon(_icon(category)),
                      title: Text(category.label),
                      value: state.enabled.contains(category),
                      onChanged: state.saving
                          ? null
                          : (value) => cubit.setEnabled(category, value),
                    ),
                  ),
              if (kIsWeb && state.ready && cubit.push != null)
                TalkPushTile(
                  push: cubit.push!,
                  followedReplies: state.enabled.contains(
                    ClubAlertCategory.forumReplies,
                  ),
                ),
              if (kIsWeb && state.ready && cubit.push != null &&
                  cubit.available.contains(ClubAlertCategory.carpoolCancellations))
                TalkPushTile(
                  push: cubit.push!,
                  carpool: true,
                  followedReplies: state.enabled.contains(ClubAlertCategory.carpoolCancellations),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ClubAlertsPage extends StatelessWidget {
  const ClubAlertsPage({super.key, this.association});

  final MobileAssociationModel? association;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<ClubAlertsCubit>();
    final state = cubit.state;
    final alerts = state.visible.toList(growable: false);
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: const PulsePageHeader(title: 'Alertes du club'),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: state.ready ? cubit.refresh : cubit.initialize,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: PulseTheme.pagePadding,
              children: [
                if (alerts.isNotEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      children: [
                        if (state.unreadCount > 0)
                          TextButton(
                            onPressed: () => cubit.markRead(
                              alerts.map((alert) => alert.key),
                            ),
                            child: const Text('Tout marquer comme lu'),
                          ),
                        TextButton.icon(
                          onPressed: () =>
                              _confirmClear(context, cubit, alerts),
                          style: TextButton.styleFrom(
                            foregroundColor: theme.colorScheme.error,
                          ),
                          icon: const Icon(Icons.delete_sweep_outlined),
                          label: const Text('Tout effacer'),
                        ),
                      ],
                    ),
                  ),
                if (state.fetchFailed || state.storageFailed)
                  ListTile(
                    title: Text(
                      state.storageFailed
                          ? 'Impossible d’enregistrer les changements.'
                          : 'Certaines alertes sont indisponibles.',
                    ),
                    trailing: TextButton(
                      onPressed: cubit.retry,
                      child: const Text('Réessayer'),
                    ),
                  ),
                if (state.loading && alerts.isEmpty)
                  const Center(child: CircularProgressIndicator())
                else if (alerts.isEmpty &&
                    !state.fetchFailed &&
                    !state.storageFailed)
                  Text(
                    cubit.available.any(state.enabled.contains)
                        ? 'Aucune alerte pour le moment.'
                        : 'Tes alertes sont désactivées pour ce club.',
                  ),
                for (final alert in alerts)
                  _ClubAlertCard(
                    key: ValueKey(alert.key),
                    alert: alert,
                    unread: !state.readKeys.contains(alert.key),
                    onOpen: () {
                      cubit.markRead([alert.key]);
                      _openAlert(context, alert);
                    },
                    onDismiss: () => cubit.dismiss([alert.key]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    ClubAlertsCubit cubit,
    List<ClubAlert> alerts,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Theme(
        data: PulseTheme.build(Theme.of(context).brightness),
        child: AlertDialog(
          title: const Text('Effacer toutes les alertes ?'),
          content: const Text(
            'Les alertes affichées seront effacées sur cet appareil.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Tout effacer'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && context.mounted) {
      await cubit.dismiss(alerts.map((alert) => alert.key));
    }
  }

  void _openAlert(BuildContext context, ClubAlert alert) {
    switch (alert) {
      case CarpoolCancellationAlert():
        // The notice is shown in full in the inbox. Its ride has been deleted.
        return;
      case MessageAlert():
        ClubMessagePage.open(
          context,
          alert.message,
          association:
              association ?? context.read<ClubAlertsCubit>().association,
        );
      case ForumReplyAlert():
        final club = association ?? context.read<ClubAlertsCubit>().association;
        if (club == null) return;
        final alerts = context.read<ClubAlertsCubit>();
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ForumTopicPage(
              topicId: alert.topicId,
              association: club,
              alerts: alerts,
            ),
          ),
        );
      case AppointmentAlert():
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TrainingDetailPage(
              training: alert.appointment,
              apiClient: ApiClient(AuthStorage()),
              isEvent: alert.category == ClubAlertCategory.events,
              association: association,
            ),
          ),
        );
    }
  }
}

class _ClubAlertCard extends StatelessWidget {
  const _ClubAlertCard({
    super.key,
    required this.alert,
    required this.unread,
    required this.onOpen,
    required this.onDismiss,
  });

  final ClubAlert alert;
  final bool unread;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final cancellation = alert is CarpoolCancellationAlert
        ? alert as CarpoolCancellationAlert
        : null;
    final accent = switch (alert.category) {
      ClubAlertCategory.carpoolCancellations => Color(
        dark ? 0xffffc588 : 0xff864b07,
      ),
      ClubAlertCategory.forumReplies => Color(dark ? 0xffe7a6df : 0xff862679),
      ClubAlertCategory.messages => Color(dark ? 0xFFC69BFF : 0xFF6934B6),
      ClubAlertCategory.events => theme.colorScheme.primary,
      ClubAlertCategory.trainings => Color(dark ? 0xFF5FE1CA : 0xFF00786B),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: PulseTheme.cardRadius,
        side: BorderSide(color: accent.withValues(alpha: .6)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 4),
        leading: Icon(_icon(alert.category), color: accent),
        title: Text(alert.title),
        subtitle: cancellation == null
            ? Text(alert.category.label, style: TextStyle(color: accent))
            : Text(cancellation.body),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (unread)
              Semantics(
                label: 'Non lue',
                child: Icon(Icons.circle, size: 10, color: accent),
              )
            else if (cancellation == null)
              const Icon(Icons.chevron_right),
            IconButton(
              tooltip: 'Effacer l’alerte',
              onPressed: onDismiss,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        onTap: onOpen,
      ),
    );
  }
}

IconData _icon(ClubAlertCategory category) => switch (category) {
  ClubAlertCategory.carpoolCancellations => Icons.directions_car_outlined,
  ClubAlertCategory.messages => Icons.campaign_outlined,
  ClubAlertCategory.forumReplies => Icons.forum_outlined,
  ClubAlertCategory.events => Icons.event_outlined,
  ClubAlertCategory.trainings => Icons.fitness_center_outlined,
};
