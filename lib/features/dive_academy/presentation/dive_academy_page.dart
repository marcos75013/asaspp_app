import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/pulse_theme.dart';
import 'academy_progress_page.dart';
import 'academy_reviews_page.dart';
import 'academy_destinations.dart';
import '../../../core/storage/auth_storage.dart';
import '../data/academy_game_api.dart';
import '../../../core/widgets/pulse_page_header.dart';
import '../../context/cubit/context_cubit.dart';
import '../../context/cubit/context_state.dart';
import '../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../notifications/presentation/pages/club_alerts_pages.dart';

class DiveAcademyPage extends StatelessWidget {
  const DiveAcademyPage({super.key, this.alerts, this.catalogueApi});

  static const path = '/dive-academy';

  final ClubAlertsCubit? alerts;
  final AcademyGameApi? catalogueApi;

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: BlocBuilder<ContextCubit, ContextState>(
        builder: (context, state) {
          final club = state.status == ContextStatus.loaded
              ? state.context?.currentAssociation
              : null;
          final available = club?.diveAcademyEnabled == true;
          return Scaffold(
            appBar: PulsePageHeader(
              title: available ? 'Dive Academy' : 'MultiAsso',
              associationName: available ? club?.associationName : null,
              logoUrl: available ? club?.logoUrl : null,
              leading: PulseHeaderAction(
                tooltip: 'Retour',
                icon: const BackButtonIcon(),
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/home');
                  }
                },
              ),
              actions: [
                if (available &&
                    alerts?.association?.associationId == club?.associationId)
                  ClubAlertsAction(alerts: alerts),
              ],
            ),
            body: SafeArea(
              child: switch (state.status) {
                ContextStatus.initial || ContextStatus.loading => const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Chargement',
                  ),
                ),
                ContextStatus.error => _AcademyNotice(
                  message: 'Impossible de charger ton association.',
                  button: 'Réessayer',
                  onPressed: context.read<ContextCubit>().loadContext,
                ),
                ContextStatus.loaded when available => _AcademyHome(
                  clubId: club!.associationId,
                  catalogueApi: catalogueApi,
                ),
                ContextStatus.loaded => _AcademyNotice(
                  message: 'Cet espace est indisponible pour ton association.',
                  button: 'Retour à l’accueil',
                  onPressed: () => context.go('/home'),
                ),
              },
            ),
          );
        },
      ),
    );
  }
}

class _AcademyHome extends StatelessWidget {
  const _AcademyHome({required this.clubId, this.catalogueApi});
  final int clubId;
  final AcademyGameApi? catalogueApi;

  static const topics = [
    (
      title: 'Préparation et matériel',
      subtitle: 'Palanquée, briefing et équipement',
      detail:
          'Les futures activités porteront sur la préparation d’une plongée et la découverte du matériel.',
      icon: Icons.checklist_rounded,
      accent: PulseAccent.teal,
    ),
    (
      title: 'Technique de plongée',
      subtitle: 'Flottabilité, orientation et communication',
      detail:
          'Ce thème réunira les signes de plongée, le compas, le gilet et le poumon ballast.',
      icon: Icons.explore_outlined,
      accent: PulseAccent.blue,
    ),
    (
      title: 'Planification et sécurité',
      subtitle: 'Gaz, profil de plongée et prise de décision',
      detail:
          'Ce thème regroupera les futures activités sur les instruments, les risques et les décisions en palanquée.',
      icon: Icons.shield_outlined,
      accent: PulseAccent.purple,
    ),
    (
      title: 'Milieu marin',
      subtitle: 'Faune, flore et écoplongée',
      detail:
          'Les futures activités inviteront à reconnaître les espèces et à observer le milieu sous-marin.',
      icon: Icons.waves_rounded,
      accent: PulseAccent.teal,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: PulseTheme.pagePadding,
          children: [
            const _AcademyHero(),
            if (const bool.fromEnvironment('ACADEMY_LOCAL_DEMO')) ...[
              Card(
                child: ListTile(
                  leading: const Icon(Icons.history_edu_outlined),
                  title: const Text('Mes révisions'),
                  subtitle: const Text('Retrouver les exercices déjà joués'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AcademyReviewsPage(clubId: clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: const Text('Ma progression'),
                  subtitle: const Text(
                    'Mes activités affectées, mes XP et mes trophées',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AcademyProgressPage(clubId: clubId),
                    ),
                  ),
                ),
              ),
              _Catalogue(
                key: ValueKey(clubId),
                clubId: clubId,
                api: catalogueApi,
              ),
            ],
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(
                'Thèmes à explorer',
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Découvre les thèmes des prochains jeux.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            for (final topic in topics)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AcademyTopic(
                  title: topic.title,
                  subtitle: topic.subtitle,
                  detail: topic.detail,
                  icon: topic.icon,
                  accent: topic.accent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Catalogue extends StatefulWidget {
  const _Catalogue({super.key, required this.clubId, this.api});

  final int clubId;
  final AcademyGameApi? api;

  @override
  State<_Catalogue> createState() => _CatalogueState();
}

class _CatalogueState extends State<_Catalogue> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  late Future<List<Json>> activities = api.catalogue();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Json>>(
      future: activities,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator(
            semanticsLabel: 'Chargement des activités',
          );
        }
        if (snapshot.hasError) {
          return OutlinedButton(
            onPressed: () => setState(() => activities = api.catalogue()),
            child: const Text('Activités indisponibles · Réessayer'),
          );
        }
        final entries = snapshot.data!.where(
          (entry) =>
              entry['prerequisiteId'] == null &&
              academyDestinations.containsKey(entry['id']),
        );
        return Column(
          children: [
            for (final entry in entries)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.school_outlined),
                  title: Text(entry['title']),
                  subtitle: Text(entry['levels']),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations[entry['id']]!(widget.clubId),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AcademyHero extends StatelessWidget {
  const _AcademyHero();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: PulseTheme.cardRadius,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1E2D), Color(0xFF132F42), Color(0xFF164C54)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _DepthContours()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.water, color: Color(0xFF62E1CE), size: 32),
                  const SizedBox(height: 14),
                  Semantics(
                    header: true,
                    child: Text.rich(
                      const TextSpan(
                        text: 'Dive ',
                        children: [
                          TextSpan(
                            text: 'Academy',
                            style: TextStyle(color: Color(0xFF62E1CE)),
                          ),
                        ],
                      ),
                      style: text.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFE8F4F6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'L’académie de jeux de plongée de ton club.',
                    style: text.bodyLarge?.copyWith(
                      color: const Color(0xFFE8F4F6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AcademyTopic extends StatelessWidget {
  const _AcademyTopic({
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String subtitle;
  final String detail;
  final IconData icon;
  final PulseAccent accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = accent.colors(theme.brightness);
    final shape = RoundedRectangleBorder(
      borderRadius: PulseTheme.cardRadius,
      side: BorderSide(color: theme.colorScheme.outlineVariant),
    );
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey(title),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(icon, color: colors.foreground),
          ),
        ),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(subtitle),
        expandedAlignment: AlignmentDirectional.centerStart.resolve(
          Directionality.of(context),
        ),
        children: [Text(detail)],
      ),
    );
  }
}

class _AcademyNotice extends StatelessWidget {
  const _AcademyNotice({
    required this.message,
    required this.button,
    required this.onPressed,
  });

  final String message;
  final String button;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: PulseTheme.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onPressed, child: Text(button)),
          ],
        ),
      ),
    );
  }
}

/// Decorative depth lines drawn for the Academy, independent of screen size.
class _DepthContours extends CustomPainter {
  const _DepthContours();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x3362E1CE);
    for (var index = 0; index < 6; index++) {
      final inset = index * 13.0;
      final line = Path()
        ..moveTo(size.width * 0.53 + inset, -12)
        ..cubicTo(
          size.width * 0.59 + inset,
          size.height * 0.35,
          size.width * 0.92 + inset,
          size.height * 0.17,
          size.width * 0.77 + inset,
          size.height * 0.61,
        )
        ..quadraticBezierTo(
          size.width * 0.66 + inset,
          size.height * 0.91,
          size.width * 1.05 + inset,
          size.height + 5,
        );
      canvas.drawPath(line, stroke);
    }
    canvas.drawCircle(Offset(size.width * 0.91, size.height * 0.31), 6, stroke);
    canvas.drawCircle(Offset(size.width * 0.95, size.height * 0.20), 3, stroke);
  }

  @override
  bool shouldRepaint(covariant _DepthContours oldDelegate) => false;
}
