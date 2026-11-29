import 'features/notifications/data/club_push_target.dart';
import 'features/forum/presentation/forum_page.dart';
import 'features/forum/data/forum_repository.dart';
import 'features/events/data/services/association_about_repository.dart';
import 'core/widgets/pulse_gradient_heading.dart';
import 'core/widgets/pulse_navigation_bar.dart';
import 'core/widgets/pulse_page_header.dart';
import 'core/widgets/pulse_section_title.dart';
import 'core/widgets/pulse_service_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/network/api_client.dart';
import 'core/storage/auth_storage.dart';
import 'core/theme/pulse_theme.dart';
import 'features/annonces/data/services/mobile_ads_api_service.dart';
import 'features/annonces/presentation/pages/ads_page.dart';
import 'features/events/presentation/pages/training_calendar_page.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/gallery/data/services/mobile_gallery_api_service.dart';
import 'features/gallery/presentation/pages/gallery_page.dart';
import 'features/home/data/services/mobile_event_api_service.dart';
import 'features/home/presentation/cubit/home_cubit.dart';
import 'features/messages/data/services/mobile_message_api_service.dart';
import 'features/messages/presentation/cubit/message_cubit.dart';
import 'features/notifications/presentation/pages/club_alerts_pages.dart';
import 'features/notifications/presentation/widgets/club_alerts_scope.dart';
import 'features/context/cubit/context_cubit.dart';
import 'features/context/cubit/context_state.dart';
import 'features/splash/presentation/pages/splash_screen.dart';

import 'features/events/presentation/pages/about_us_page.dart';
import 'features/home/presentation/pages/club_message_card.dart';
import 'features/user/presentation/pages/member_profile_page.dart';

class MainScaffold extends StatefulWidget {
  final ApiClient? apiClient;

  final ClubPushTarget? pushTarget;
  const MainScaffold({super.key, this.apiClient, this.pushTarget});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _currentIndex = 0;
  ClubPushTarget? _scheduledTarget;

  late final List<Widget> _pages;
  late final ApiClient _apiClient;

  @override
  void initState() {
    super.initState();

    final authStorage = AuthStorage();
    final apiClient = _apiClient = widget.apiClient ?? ApiClient(authStorage);

    _pages = [
      MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) =>
                HomeCubit(eventRepository: MobileEventApiService(apiClient))
                  ..loadEvents(),
          ),
          BlocProvider(
            create: (_) => MessageCubit(
              messageRepository: MobileMessageApiService(apiClient),
            )..loadMessages(),
          ),
        ],
        child: HomePage(apiClient: apiClient),
      ),
      TrainingCalendarPage(apiClient: apiClient),
      _ClubTab(apiClient: apiClient),
      const _ServicesTab(),
      _AdsTab(apiClient: apiClient),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ContextCubit, ContextState>(
      builder: (context, state) {
        final profile = state.context;
        if (profile == null) {
          return StartupView(
            onRetry: state.status == ContextStatus.error
                ? context.read<ContextCubit>().loadContext
                : null,
          );
        }
        final association = profile.currentAssociation;
        final shell = PopScope<Object?>(
          canPop: _currentIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _currentIndex != 0) {
              setState(() => _currentIndex = 0);
            }
          },
          child: Scaffold(
            body: _pages[_currentIndex],
            bottomNavigationBar: PulseNavigationBar(
              selectedIndex: _currentIndex,
              imageUrl: association?.navigationImageUrl,
              onSelected: (index) => setState(() => _currentIndex = index),
            ),
          ),
        );
        return ClubAlertsScope(
          client: _apiClient,
          memberId: profile.user.id,
          association: association,
          child: Builder(
            builder: (inner) {
              final target = widget.pushTarget;
              if (target == null) _scheduledTarget = null;
              if (target != null &&
                  target != _scheduledTarget &&
                  association != null) {
                _scheduledTarget = target;
                final alerts = ClubAlertsScope.of(inner);
                WidgetsBinding.instance.addPostFrameCallback((_) async {
                  if (!inner.mounted || widget.pushTarget != target) return;
                  final navigator = Navigator.of(inner);
                  final messenger = ScaffoldMessenger.of(inner);
                  inner.go('/home');
                  if (profile.user.id != target.member ||
                      association.associationId != target.club) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Cette notification concerne un autre compte ou club.',
                        ),
                      ),
                    );
                    return;
                  }
                  if (target.topic == null) {
                    if (alerts == null || alerts.isClosed) return;
                    navigator.push(
                      MaterialPageRoute<void>(
                        builder: (_) => BlocProvider.value(
                          value: alerts,
                          child: ClubAlertsPage(association: association),
                        ),
                      ),
                    );
                  } else {
                    navigator.push(
                      MaterialPageRoute<void>(
                        builder: (_) => ForumTopicPage(
                          topicId: target.topic!,
                          association: association,
                          alerts: alerts,
                          repository: ForumRepository(
                            target.club,
                            client: _apiClient,
                          ),
                        ),
                      ),
                    );
                  }
                  if (alerts == null || alerts.isClosed) return;
                  if (!alerts.state.ready) {
                    await alerts.stream.firstWhere(
                      (state) => state.ready || state.storageFailed,
                      orElse: () => alerts.state,
                    );
                  }
                  if (alerts.isClosed) return;
                  if (target.topic == null) {
                    await alerts.refresh();
                    if (!alerts.isClosed) {
                      await alerts.markRead([
                        'carpoolCancellations:${target.alertId}',
                      ]);
                    }
                  } else {
                    await alerts.markRead(['forumReplies:${target.alertId}']);
                  }
                });
              }
              return shell;
            },
          ),
        );
      },
    );
  }
}

void _openPage(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

class _TabSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _TabSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final mobileContext = context.watch<ContextCubit>().state.context;
    final association = mobileContext?.currentAssociation;
    return Theme(
      data: PulseTheme.build(Theme.of(context).brightness),
      child: Scaffold(
        appBar: PulsePageHeader(
          title: title,
          associationName: association?.associationName,
          logoUrl: association?.logoUrl,
          showBack: false,
          centered: false,
          actions: const [ClubAlertsAction(), ProfileHeaderAction()],
          onSwitch:
              mobileContext != null && mobileContext.associations.length > 1
              ? () => context.go('/association-selection', extra: mobileContext)
              : null,
        ),
        body: ListView(padding: PulseTheme.pagePadding, children: children),
      ),
    );
  }
}

class _AdsTab extends StatelessWidget {
  const _AdsTab({required this.apiClient});

  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    final mobileContext = context.watch<ContextCubit>().state.context;
    final association = mobileContext?.currentAssociation;
    if (association == null || !association.modules.contains('MARKETPLACE')) {
      return const _TabSection(
        title: 'Annonces',
        children: [
          Text('Les annonces ne sont pas disponibles pour cette association.'),
        ],
      );
    }

    return AdsPage(
      key: ValueKey(association.associationId),
      repository: MobileAdsApiService(apiClient),
      association: association,
      asTab: true,
      onSwitch: mobileContext!.associations.length > 1
          ? () => context.go('/association-selection', extra: mobileContext)
          : null,
    );
  }
}

class _TabLink extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? description;
  final Color? accent;

  const _TabLink(
    this.icon,
    this.label,
    this.onTap, {
    this.description,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = accent;
    return Card(
      margin: tint == null ? null : const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: tint == null
            ? Icon(icon)
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(icon, color: tint, size: 22),
                ),
              ),
        title: Text(
          label,
          style: tint == null
              ? null
              : theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
        ),
        subtitle: description == null
            ? null
            : Text(
                description!,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _ClubTab extends StatelessWidget {
  final ApiClient apiClient;
  const _ClubTab({required this.apiClient});

  @override
  Widget build(BuildContext context) {
    final mobileContext = context.watch<ContextCubit>().state.context;
    final association = mobileContext?.currentAssociation;
    final modules = association?.modules ?? const <String>[];
    return _TabSection(
      title: 'Club',
      children: [
        Builder(
          builder: (context) {
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            final dark = theme.brightness == Brightness.dark;
            final purple = dark
                ? const Color(0xFFD8B8FF)
                : const Color(0xFF6934B6);
            void openForum() {
              if (association == null) return;
              _openPage(
                context,
                ForumPage(
                  association: association,
                  alerts: ClubAlertsScope.of(context),
                  repository: ForumRepository(
                    association.associationId,
                    client: apiClient,
                  ),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'MA COMMUNAUTÉ',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: purple,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const PulseGradientHeading(prefix: 'La vie du', accent: 'club'),
                const SizedBox(height: 4),
                Text(
                  'Tout ce qui nous rassemble.',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                if (association != null) ...[
                  Material(
                    color: Colors.transparent,
                    borderRadius: PulseTheme.cardRadius,
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: const BoxDecoration(
                        gradient: PulseTheme.gradient,
                      ),
                      child: InkWell(
                        onTap: openForum,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'À toi la parole !',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Découvre les discussions du moment.',
                                style: TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (modules.contains('CLUB_COMMUNICATION'))
                  _TabLink(
                    Icons.campaign_outlined,
                    'Actualités',
                    () => _openPage(
                      context,
                      BlocProvider(
                        create: (_) => MessageCubit(
                          messageRepository: MobileMessageApiService(
                            apiClient,
                            associationId: association?.associationId,
                          ),
                        )..loadMessages(),
                        child: ClubNewsPage(association: association),
                      ),
                    ),
                    description: 'Les communications officielles',
                    accent: colors.primary,
                  ),
                if (association != null)
                  _TabLink(
                    Icons.forum_outlined,
                    'Forum de discussions',
                    openForum,
                    description: 'Échange, questionne et partage',
                    accent: purple,
                  ),
                if (modules.contains('PHOTO_GALLERY'))
                  _TabLink(
                    Icons.photo_library_outlined,
                    'Galerie',
                    () => _openPage(
                      context,
                      GalleryPage(
                        repository: MobileGalleryApiService(apiClient),
                        association: association,
                      ),
                    ),
                    description: 'Nos aventures en images',
                    accent: purple,
                  ),
                _TabLink(
                  Icons.groups_outlined,
                  'Qui sommes-nous',
                  () => _openPage(
                    context,
                    AboutUsPage(
                      repository: AssociationAboutApiService(apiClient),
                      association: association,
                    ),
                  ),
                  description: 'Présentation, valeurs et organigramme',
                  accent: colors.primary,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ServicesTab extends StatelessWidget {
  const _ServicesTab();

  @override
  Widget build(BuildContext context) {
    final mobileContext = context.watch<ContextCubit>().state.context;
    final association = mobileContext?.currentAssociation;
    final modules = association?.modules ?? const <String>[];
    return _TabSection(
      title: 'Services',
      children: [
        const _ServicesIntro(),
        if (modules.contains('QUIZ') ||
            modules.contains('DOCUMENT_LIBRARY')) ...[
          const PulseSectionTitle('Apprendre et progresser'),
          for (final service in [PulseService.quiz, PulseService.library])
            if (service.isAvailable(modules))
              PulseServiceTile(service: service),
        ],
        const PulseSectionTitle('Vie pratique'),
        const PulseServiceTile(service: PulseService.payments),
      ],
    );
  }
}

class _ServicesIntro extends StatelessWidget {
  const _ServicesIntro();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.brightness == Brightness.dark
        ? PulseService.quiz.darkAccent
        : PulseService.quiz.lightAccent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'MES SERVICES',
          style: theme.textTheme.labelSmall?.copyWith(
            color: accent,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        const PulseGradientHeading(prefix: 'À toi de', accent: 'jouer.'),
        const SizedBox(height: 4),
        Text(
          'Tous les outils de ton association.',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
