import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/widgets/pulse_appearance_menu.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../../core/widgets/pulse_section_title.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/data/models/association_role.dart';
import 'user_profile_sheet.dart';

class ProfileHeaderAction extends StatelessWidget {
  const ProfileHeaderAction({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<ContextCubit?>();
    final user = cubit?.state.context?.user;
    if (cubit == null || user == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 16),
      child: IconButton(
        tooltip: 'Mon profil',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BlocProvider.value(
              value: cubit,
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
    final user = profile?.user;
    final name = [user?.firstName ?? '', user?.lastName ?? ''].join(' ').trim();
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final canSwitch = profile != null && profile.associations.length > 1;
    void switchAssociation() =>
        context.go('/association-selection', extra: profile);

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Profil',
          associationName: association?.associationName,
          logoUrl: association?.logoUrl,
          centered: false,
          onSwitch: canSwitch ? switchAssociation : null,
        ),
        body: SafeArea(
          child: ListView(
            padding: PulseTheme.pagePadding,
            children: [
              if (profile == null)
                _ProfileLink(
                  icon: Icons.refresh,
                  label: 'Actualiser le profil',
                  onTap: cubit.loadContext,
                )
              else ...[
                const SizedBox(height: 16),
                Column(
                  children: [
                    MemberAvatar(radius: 34, url: user?.avatarUrl, name: name),
                    const SizedBox(height: 10),
                    PulseGradientHeading(
                      accent: name.isEmpty ? 'Mon profil' : name,
                      textAlign: TextAlign.center,
                    ),
                    if (association != null) ...[
                      Text(
                        association.associationName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Chip(
                        backgroundColor: theme.colorScheme.primaryContainer,
                        labelStyle: TextStyle(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                        label: Text(
                          association.role == AssociationRole.admin
                              ? 'Administrateur'
                              : 'Membre',
                        ),
                      ),
                    ],
                  ],
                ),
                const PulseSectionTitle('Mon compte'),
                _ProfileLink(
                  icon: Icons.person_outline,
                  label: 'Mes informations',
                  description: 'Photo, e-mail et téléphone',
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
                if (canSwitch)
                  _ProfileLink(
                    icon: Icons.swap_horiz,
                    label: 'Changer d’association',
                    onTap: switchAssociation,
                  ),
                const PulseSectionTitle('Préférences'),
                const Card(child: PulseAppearanceMenu(tile: true)),
                if (association?.role == AssociationRole.admin) ...[
                  const PulseSectionTitle('Administration'),
                  _ProfileLink(
                    icon: Icons.admin_panel_settings_outlined,
                    label: 'Espace admin',
                    description: 'Gérer mon association',
                    onTap: () => context.go('/admin-home'),
                  ),
                ],
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: () => _confirmLogout(context),
                    child: const Text('Se déconnecter'),
                  ),
                ),
              ],
            ],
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

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({
    required this.icon,
    required this.label,
    required this.onTap,
    this.description,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? description;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        subtitle: description == null ? null : Text(description!),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
