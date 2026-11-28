import '../../../../core/widgets/pulse_section_title.dart';
import '../../../../core/widgets/pulse_service_tile.dart';
import '../../../../core/theme/pulse_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/app_drawer.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/cubit/context_state.dart';
import '../../../messages/presentation/cubit/message_cubit.dart';
import '../../../user/presentation/pages/user_profile_sheet.dart';
import '../cubit/home_cubit.dart';
import '../widgets/next_events_carousel.dart';
import 'club_message_card.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _refreshContent(BuildContext context) async {
    await Future.wait([
      context.read<HomeCubit>().loadEvents(),
      context.read<MessageCubit>().loadMessages(),
    ]);
  }

  void _openUserProfile(BuildContext context, ContextState state) {
    final user = state.context?.user;
    final association = state.context?.currentAssociation;

    if (user == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return BlocProvider.value(
          value: context.read<ContextCubit>(),
          child: UserProfileSheet(user: user, association: association),
        );
      },
    );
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
              actions: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 16),
                  child: PulseHeaderAction(
                    tooltip: 'Mon profil',
                    onPressed: user == null
                        ? null
                        : () => _openUserProfile(context, contextState),
                    icon: MemberAvatar(
                      radius: 15,
                      url: user?.avatarUrl,
                      name: name,
                    ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: RefreshIndicator(
                onRefresh: () => _refreshContent(context),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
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
                      const ClubMessageCard(),
                    ],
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
