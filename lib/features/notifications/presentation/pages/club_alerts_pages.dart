import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../events/presentation/pages/training_detail_page.dart';
import '../../../home/presentation/pages/club_message_card.dart';
import '../../data/club_alert.dart';
import '../cubit/club_alerts_cubit.dart';
import '../widgets/club_alerts_scope.dart';

class ClubAlertsAction extends StatelessWidget {
  const ClubAlertsAction({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = ClubAlertsScope.of(context);
    if (cubit == null || cubit.available.isEmpty) {
      return const SizedBox.shrink();
    }
    final association = context
        .read<ContextCubit?>()
        ?.state
        .context
        ?.currentAssociation;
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
                if (state.unreadCount > 0)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () =>
                          cubit.markRead(alerts.map((alert) => alert.key)),
                      child: const Text('Tout marquer comme lu'),
                    ),
                  ),
                if (state.fetchFailed || state.storageFailed)
                  ListTile(
                    title: Text(
                      state.fetchFailed
                          ? 'Certaines alertes sont indisponibles.'
                          : 'Impossible d’enregistrer l’état de lecture.',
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
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: Icon(_icon(alert.category)),
                      title: Text(alert.title),
                      subtitle: Text(alert.category.label),
                      trailing: state.readKeys.contains(alert.key)
                          ? const Icon(Icons.chevron_right)
                          : Semantics(
                              label: 'Non lue',
                              child: Icon(
                                Icons.circle,
                                size: 10,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                      onTap: () {
                        cubit.markRead([alert.key]);
                        _openAlert(context, alert);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openAlert(BuildContext context, ClubAlert alert) {
    switch (alert) {
      case MessageAlert():
        showClubMessage(context, alert.message);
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

IconData _icon(ClubAlertCategory category) => switch (category) {
  ClubAlertCategory.messages => Icons.campaign_outlined,
  ClubAlertCategory.events => Icons.event_outlined,
  ClubAlertCategory.trainings => Icons.fitness_center_outlined,
};
