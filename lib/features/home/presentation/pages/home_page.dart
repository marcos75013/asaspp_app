import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../forum/presentation/forum_page.dart';
import '../../../forum/data/forum_repository.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../notifications/presentation/widgets/club_alerts_scope.dart';
import '../../../../core/widgets/pulse_section_title.dart';
import '../../../../core/widgets/pulse_service_tile.dart';
import '../../../../core/theme/pulse_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/app_drawer.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/cubit/context_state.dart';
import '../../../messages/presentation/cubit/message_cubit.dart';
import '../../../notifications/presentation/pages/club_alerts_pages.dart';
import '../../../user/presentation/pages/member_profile_page.dart';
import '../cubit/home_cubit.dart';
import '../widgets/next_events_carousel.dart';
import 'club_message_card.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, this.apiClient});
  final ApiClient? apiClient;

  Future<void> _refreshContent(BuildContext context) async {
    await Future.wait([
      context.read<HomeCubit>().loadEvents(),
      context.read<MessageCubit>().loadMessages(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ContextCubit, ContextState>(
      builder: (context, contextState) {
        final user = contextState.context?.user;
        final association = contextState.context?.currentAssociation;
        final modules = association?.modules ?? const <String>[];

        final theme = PulseTheme.build(Theme.of(context).brightness);
        final name = user?.firstName.trim() ?? '';
        final mobileContext = contextState.context;
        final shortcuts = PulseService.values.where(
          (service) => service.isAvailable(modules),
        );

        return Theme(
          data: theme,
          child: Scaffold(
            drawer: const AppDrawer(),
            appBar: PulsePageHeader(
              title: 'Accueil',
              associationName: association?.associationName ?? 'MultiAsso',
              logoUrl: association?.logoUrl,
              centered: false,
              showBack: false,
              onSwitch:
                  mobileContext != null && mobileContext.associations.length > 1
                  ? () => context.go(
                      '/association-selection',
                      extra: mobileContext,
                    )
                  : null,
              leading: Builder(
                builder: (context) => PulseHeaderAction(
                  tooltip: 'Ouvrir le menu',
                  onPressed: Scaffold.of(context).openDrawer,
                  icon: const Icon(Icons.menu),
                ),
              ),
              actions: const [ClubAlertsAction(), ProfileHeaderAction()],
            ),
            body: SafeArea(
              child: RefreshIndicator(
                onRefresh: () => _refreshContent(context),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: PulseTheme.pagePadding,
                  children: [
                    PulseGradientHeading(
                      prefix: name.isEmpty ? '' : 'Salut,',
                      accent: name.isEmpty ? 'Bienvenue' : '$name !',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Prêt pour la prochaine aventure ?',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (modules.contains('EVENTS')) ...[
                      const PulseSectionTitle('Prochain rendez-vous'),
                      const NextEventsCarousel(),
                    ],
                    const PulseSectionTitle('Accès rapides'),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns =
                            constraints.maxWidth < 320 ||
                                MediaQuery.textScalerOf(context).scale(14) > 20
                            ? 2
                            : 3;
                        const gap = 8.0;
                        final width =
                            (constraints.maxWidth - gap * (columns - 1)) /
                            columns;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final service in shortcuts)
                              SizedBox(
                                width: width,
                                child: PulseServiceTile(
                                  service: service,
                                  compact: true,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (modules.contains('CLUB_COMMUNICATION')) ...[
                      const PulseSectionTitle('La vie du club'),
                      ClubMessageCard(association: association),
                    ],
                    if (association != null)
                      _ForumPreview(
                        key: ValueKey(association.associationId),
                        association: association,
                        client: apiClient,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ForumPreview extends StatefulWidget {
  const _ForumPreview({super.key, required this.association, this.client});
  final MobileAssociationModel association;
  final ApiClient? client;
  @override
  State<_ForumPreview> createState() => _ForumPreviewState();
}

class _ForumPreviewState extends State<_ForumPreview> {
  late final repository = ForumRepository(
    widget.association.associationId,
    client: widget.client ?? ApiClient(AuthStorage()),
  );
  late Future<List<ForumTopic>> topics = repository.topics(page: 0);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ForumTopic>>(
    future: topics,
    builder: (context, snapshot) {
      final topic = snapshot.data?.firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PulseSectionTitle('Ça discute au club'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.forum_outlined),
              trailing: const Icon(Icons.chevron_right),
              title: Text(topic?.title ?? 'Forum de discussions'),
              subtitle: Text(
                topic == null
                    ? 'Ouvrir les espaces de discussion'
                    : '${topic.replyCount} réponse${topic.replyCount > 1 ? "s" : ""}',
              ),
              onTap: () async {
                final alerts = ClubAlertsScope.of(context);
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => topic == null
                        ? ForumPage(
                            association: widget.association,
                            repository: repository,
                            alerts: alerts,
                          )
                        : ForumTopicPage(
                            topicId: topic.id,
                            association: widget.association,
                            repository: repository,
                            alerts: alerts,
                          ),
                  ),
                );
                if (mounted)
                  setState(() => topics = repository.topics(page: 0));
              },
            ),
          ),
        ],
      );
    },
  );
}
