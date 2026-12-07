import 'package:flutter/gestures.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../events/data/services/association_about_repository.dart';
import '../../../events/presentation/pages/about_us_page.dart';
import '../../../gallery/data/services/mobile_gallery_api_service.dart';
import '../../../gallery/presentation/pages/gallery_page.dart';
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
import '../../../context/cubit/context_cubit.dart';
import '../../../dive_academy/presentation/dive_academy_page.dart';
import '../../../dive_academy/presentation/academy_wordmark.dart';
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

        final client = apiClient ?? ApiClient(AuthStorage());
        void open(Widget page) {
          Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => page));
        }

        return Theme(
          data: theme,
          child: Scaffold(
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
                    if (contextState.status == ContextStatus.loaded &&
                        association?.diveAcademyEnabled == true) ...[
                      const SizedBox(height: 24),
                      _DiveAcademyCover(
                        onTap: () => context.push(
                          DiveAcademyPage.path,
                          extra: ClubAlertsScope.of(context),
                        ),
                      ),
                    ],
                    const PulseSectionTitle('Accès rapides'),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns =
                            constraints.maxWidth < 320 ||
                                MediaQuery.textScalerOf(context).scale(14) > 20
                            ? 2.2
                            : 3.15;
                        const gap = 8.0;
                        final width =
                            (constraints.maxWidth - gap * (columns - 1)) /
                            columns;
                        final brightness = theme.brightness;
                        final shortcutsList = [
                          for (final service in shortcuts)
                            PulseServiceTile(service: service, compact: true),
                          if (association != null) ...[
                            if (modules.contains('PHOTO_GALLERY'))
                              PulseShortcutTile(
                                label: 'Galerie photo',
                                icon: Icons.photo_library_outlined,
                                accent: PulseAccent.purple
                                    .colors(brightness)
                                    .foreground,
                                onTap: () => open(
                                  GalleryPage(
                                    association: association,
                                    alerts: ClubAlertsScope.of(context),
                                    repository: MobileGalleryApiService(client),
                                  ),
                                ),
                              ),
                            PulseShortcutTile(
                              label: 'Discussions',
                              icon: Icons.forum_outlined,
                              accent: PulseAccent.purple
                                  .colors(brightness)
                                  .foreground,
                              onTap: () => open(
                                ForumPage(
                                  association: association,
                                  repository: ForumRepository(
                                    association.associationId,
                                    client: client,
                                  ),
                                  alerts: ClubAlertsScope.of(context),
                                ),
                              ),
                            ),
                            PulseShortcutTile(
                              label: 'Qui sommes-nous',
                              icon: Icons.groups_outlined,
                              accent: PulseAccent.blue
                                  .colors(brightness)
                                  .foreground,
                              onTap: () => open(
                                AboutUsPage(
                                  association: association,
                                  repository: AssociationAboutApiService(
                                    client,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ];
                        return ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: {
                              ...ScrollConfiguration.of(context).dragDevices,
                              PointerDeviceKind.mouse,
                            },
                          ),
                          child: SingleChildScrollView(
                            key: const PageStorageKey('home-quick-access'),
                            scrollDirection: Axis.horizontal,
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final (index, shortcut)
                                      in shortcutsList.indexed)
                                    Padding(
                                      padding: EdgeInsetsDirectional.only(
                                        start: index == 0 ? 0 : gap,
                                      ),
                                      child: SizedBox(
                                        width: width,
                                        child: shortcut,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    if (modules.contains('CLUB_COMMUNICATION')) ...[
                      PulseSectionTitle(
                        'La vie du club',
                        action: (
                          label: 'Tout voir',
                          onPressed: () => open(
                            BlocProvider.value(
                              value: context.read<MessageCubit>(),
                              child: ClubNewsPage(association: association),
                            ),
                          ),
                        ),
                      ),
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

class _DiveAcademyCover extends StatelessWidget {
  const _DiveAcademyCover({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ClipRRect(
    key: const ValueKey('home-academy-cover'),
    borderRadius: PulseTheme.cardRadius,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/dive_academy/academy-cover.webp',
            excludeFromSemantics: true,
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            errorBuilder: (_, _, _) =>
                const ColoredBox(color: Color(0xff103547)),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xf00a2131),
                  Color(0xbf0a2131),
                  Color(0x000a2131),
                ],
                stops: [0, .45, .90],
              ),
            ),
          ),
        ),
        Semantics(
          button: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 168),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.water,
                              color: Color(0xff62e1ce),
                              size: 28,
                            ),
                            SizedBox(height: 10),
                            AcademyWordmark(),
                            SizedBox(height: 6),
                            Text(
                              'Apprends la plongée en jouant',
                              style: TextStyle(color: Color(0xffdbf2f1)),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8),
                      CircleAvatar(
                        backgroundColor: Color(0xff71e6d3),
                        foregroundColor: Color(0xff082735),
                        child: Icon(Icons.arrow_forward_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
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

  Future<void> _openForum({ForumTopic? topic}) async {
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
    if (!mounted) return;
    final refreshedTopics = repository.topics(page: 0);
    setState(() {
      topics = refreshedTopics;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ForumTopic>>(
    future: topics,
    builder: (context, snapshot) {
      final topic = snapshot.data?.firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PulseSectionTitle(
            'Ça discute au club',
            action: (label: 'Forum', onPressed: _openForum),
          ),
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
              onTap: () => _openForum(topic: topic),
            ),
          ),
        ],
      );
    },
  );
}
