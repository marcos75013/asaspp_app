import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../widgets/admin_access_guard.dart';
import '../../data/admin_api.dart';
import 'album_management_page.dart';
import 'create_album_form.dart';
import 'create_event_form.dart';
import 'create_training_form.dart';
import 'document_form.dart';
import 'payment_link_form.dart';
import 'write_message_form.dart';

class HomePageAdmin extends StatelessWidget {
  const HomePageAdmin({super.key, required this.association});
  final MobileAssociationModel association;

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final dark = theme.brightness == Brightness.dark;
    final accent = Color(dark ? 0xffd8b8ff : 0xff6934b6);
    final albumApi = AdminApi(associationId: association.associationId);
    final groups = [
      (
        'Agenda',
        [
          (Icons.event_outlined, 'Créer un événement', const CreateEventForm()),
          (
            Icons.fitness_center_outlined,
            'Créer un entraînement',
            const CreateTrainingForm(),
          ),
        ],
      ),
      (
        'Vie du club',
        [
          (
            Icons.campaign_outlined,
            'Publier un message',
            const WriteMessageForm(),
          ),
          (
            Icons.photo_library_outlined,
            'Créer un album photo',
            CreateAlbumForm(api: albumApi),
          ),
          (
            Icons.photo_album_outlined,
            'Gérer les albums photo',
            AlbumManagementPage(api: albumApi),
          ),
        ],
      ),
      (
        'Ressources',
        [
          (
            Icons.credit_card_rounded,
            'Ajouter un lien de paiement',
            const PaymentLinkForm(),
          ),
          (
            Icons.folder_open_rounded,
            'Ajouter un fichier ou un lien',
            const DocumentForm(),
          ),
        ],
      ),
    ];

    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: PulsePageHeader(
          title: 'Espace administrateur',
          associationName: association.associationName,
          logoUrl: association.logoUrl,
          leading: PulseHeaderAction(
            tooltip: 'Retour',
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                context.go('/home');
              }
            },
            icon: const BackButtonIcon(),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: PulseTheme.cardRadius,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: dark
                            ? const [Color(0xff332648), Color(0xff211e38)]
                            : const [Color(0xffefe5ff), Color(0xfff4f0ff)],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Icon(
                            Icons.admin_panel_settings_outlined,
                            size: 32,
                            color: accent,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                'Espace administrateur',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (final (label, actions) in groups) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 20, 0, 8),
                      child: Semantics(
                        header: true,
                        child: Text(
                          label,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final (index, action) in actions.indexed) ...[
                            if (index > 0)
                              Divider(
                                height: 1,
                                indent: 72,
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 3,
                              ),
                              minVerticalPadding: 10,
                              leading: Container(
                                width: 42,
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: accent.withValues(
                                    alpha: dark ? .12 : .09,
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(action.$1, color: accent, size: 23),
                              ),
                              title: Text(
                                action.$2,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              onTap: () =>
                                  AdminAccessGuard.openPage(context, action.$3),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
