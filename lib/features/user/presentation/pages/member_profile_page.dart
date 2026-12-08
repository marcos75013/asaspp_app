import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/widgets/pulse_appearance_menu.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../../core/widgets/pulse_section_title.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/data/models/association_role.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../context/data/models/mobile_user_model.dart';
import '../../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../../notifications/presentation/pages/club_alerts_pages.dart';
import '../../../notifications/presentation/widgets/club_alerts_scope.dart';
import 'user_profile_sheet.dart';

class ProfileHeaderAction extends StatelessWidget {
  const ProfileHeaderAction({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<ContextCubit?>();
    final user = cubit?.state.context?.user;
    if (cubit == null || user == null) return const SizedBox.shrink();
    final alerts = ClubAlertsScope.of(context);

    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 16),
      child: IconButton(
        tooltip: 'Mon profil',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MultiBlocProvider(
              providers: [
                BlocProvider.value(value: cubit),
                if (alerts != null) BlocProvider.value(value: alerts),
              ],
              child: const MemberProfilePage(),
            ),
          ),
        ),
        icon: MemberAvatar(
          radius: 18,
          url: user.avatarUrl,
          name: user.firstName,
        ),
      ),
    );
  }
}

class MemberProfilePage extends StatelessWidget {
  const MemberProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<ContextCubit>();
    final profile = cubit.state.context;
    final association = profile?.currentAssociation;
    final alerts = context.read<ClubAlertsCubit?>();
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final dark = theme.brightness == Brightness.dark;
    final canSwitch = profile != null && profile.associations.length > 1;
    void openAssociations() =>
        context.push('/association-selection', extra: profile);

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Profil',
          associationName: association?.associationName,
          logoUrl: association?.logoUrl,
          centered: false,
          onSwitch: canSwitch ? openAssociations : null,
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topRight,
              radius: 1,
              colors: [
                Color(dark ? 0xFF1B1734 : 0xFFF0EDFC),
                theme.scaffoldBackgroundColor,
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                  children: [
                    if (profile == null)
                      _ProfileLink(
                        icon: Icons.refresh,
                        label: 'Actualiser le profil',
                        onTap: cubit.loadContext,
                      )
                    else ...[
                      _ProfileIdentity(
                        user: profile.user,
                        association: association,
                      ),
                      const PulseSectionTitle('Mon compte'),
                      _ProfileLink(
                        icon: Icons.person_outline,
                        label: 'Mes informations',
                        description: 'Gérer mon profil personnel',
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => BlocProvider.value(
                            value: cubit,
                            child: UserProfileSheet(
                              user: profile.user,
                              association: association,
                            ),
                          ),
                        ),
                      ),
                      if (profile.associations.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _ProfileLink(
                          icon: Icons.people_outline,
                          label: 'Mes associations',
                          description: canSwitch
                              ? 'Changer d’espace associatif'
                              : 'Voir mon association',
                          tone: _ProfileTone.teal,
                          onTap: openAssociations,
                        ),
                      ],
                      const PulseSectionTitle('Préférences'),
                      const PulseAppearanceMenu(
                        child: _ProfileLink(
                          icon: Icons.light_mode_outlined,
                          label: 'Apparence',
                          description: 'Clair · Sombre · Système',
                        ),
                      ),
                      if (alerts != null) ...[
                        const SizedBox(height: 8),
                        _ProfileLink(
                          icon: Icons.notifications_outlined,
                          label: 'Notifications',
                          description: 'Gérer mes alertes',
                          tone: _ProfileTone.purple,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => BlocProvider.value(
                                value: alerts,
                                child: const ClubAlertPreferencesPage(),
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (association?.role == AssociationRole.admin) ...[
                        const PulseSectionTitle('Administration'),
                        _ProfileLink(
                          icon: Icons.settings_outlined,
                          label: 'Espace administrateur',
                          description: 'Gérer mon association',
                          tone: _ProfileTone.purple,
                          emphasized: true,
                          onTap: () => context.push('/admin-home'),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Center(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: theme.colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () => _confirmLogout(context),
                          child: const Text('Se déconnecter'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ApiClient(AuthStorage()).logout();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible de fermer la session. Réessaie.'),
          ),
        );
      }
    }
  }
}

class _ProfileIdentity extends StatelessWidget {
  const _ProfileIdentity({required this.user, required this.association});

  final MobileUserModel user;
  final MobileAssociationModel? association;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final firstName = user.firstName.trim();
    final lastName = user.lastName.trim();
    final name = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');
    final displayName = firstName.isEmpty ? lastName : firstName;
    final club = association;
    final purple = _ProfileTone.purple;
    return Column(
      children: [
        MemberAvatar(
          radius: 40,
          url: user.avatarUrl,
          name: name,
          fallbackGradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF7653D0), Color(0xFF2356BE)],
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            displayName.isEmpty ? 'Mon profil' : displayName,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: colors.onSurface,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -.8,
            ),
          ),
        ),
        if (club != null) ...[
          const SizedBox(height: 6),
          Text(
            club.associationName,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: purple.background(dark),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Text(
                club.role == AssociationRole.admin
                    ? 'Administrateur'
                    : 'Membre',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: purple.foreground(dark),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

enum _ProfileTone {
  blue(
    Color(0xFF0053D6),
    Color(0xFFA9C5FF),
    Color(0xFFEAF1FF),
    Color(0xFF193459),
  ),
  teal(
    Color(0xFF00786B),
    Color(0xFF63DBC7),
    Color(0xFFE2F8F3),
    Color(0xFF143B39),
  ),
  purple(
    Color(0xFF6934B6),
    Color(0xFFC69BFF),
    Color(0xFFF1E9FF),
    Color(0xFF33264B),
  );

  const _ProfileTone(
    this.lightInk,
    this.darkInk,
    this.lightFill,
    this.darkFill,
  );

  final Color lightInk, darkInk, lightFill, darkFill;

  Color foreground(bool dark) => dark ? darkInk : lightInk;
  Color background(bool dark) => dark ? darkFill : lightFill;
}

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({
    required this.icon,
    required this.label,
    this.onTap,
    this.description,
    this.tone = _ProfileTone.blue,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? description;
  final _ProfileTone tone;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return Card(
      color: emphasized ? tone.background(dark) : colors.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minTileHeight: 72,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        horizontalTitleGap: 10,
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: emphasized ? colors.surface : tone.background(dark),
            borderRadius: BorderRadius.circular(14),
          ),
          child: SizedBox.square(
            dimension: 44,
            child: Icon(icon, size: 22, color: tone.foreground(dark)),
          ),
        ),
        title: Text(
          label,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: description == null
            ? null
            : Text(
                description!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
        trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
        onTap: onTap,
      ),
    );
  }
}
