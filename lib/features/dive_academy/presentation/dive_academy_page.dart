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
              _LearningLink(
                icon: Icons.event_repeat_rounded,
                accent: PulseAccent.teal,
                title: 'Mes révisions',
                description: 'Les exercices à rejouer aujourd’hui',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AcademyReviewsPage(clubId: clubId),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _LearningLink(
                icon: Icons.workspace_premium_outlined,
                accent: PulseAccent.purple,
                title: 'Ma progression',
                description: 'Tes réussites et la prochaine activité',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AcademyProgressPage(clubId: clubId),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _Catalogue(
                key: ValueKey(clubId),
                clubId: clubId,
                api: catalogueApi,
              ),
            ] else ...[
              const SizedBox(height: 16),
              Text(
                'Le catalogue de ton club apparaîtra ici à son ouverture.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LearningLink extends StatelessWidget {
  const _LearningLink({
    required this.icon,
    required this.accent,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final PulseAccent accent;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = accent.colors(Theme.of(context).brightness);
    return Card(
      margin: EdgeInsets.zero,
      color: colors.background,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, size: 30, color: colors.foreground),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(description),
        trailing: const Icon(Icons.arrow_forward_rounded),
        onTap: onTap,
      ),
    );
  }
}

const _topics = [
  (
    title: 'Préparation et matériel',
    icon: Icons.checklist_rounded,
    accent: PulseAccent.teal,
    gameIds: {
      'ma-palanquee',
      'briefing-de-plongee',
      'controle-materiel',
      'montage-materiel',
    },
  ),
  (
    title: 'Technique de plongée',
    icon: Icons.explore_outlined,
    accent: PulseAccent.blue,
    gameIds: {
      'signes-de-plongee',
      'maitrise-ton-gilet',
      'poumon-ballast',
      'mission-orientation',
      'laboratoire-physique',
    },
  ),
  (
    title: 'Planification et sécurité',
    icon: Icons.shield_outlined,
    accent: PulseAccent.purple,
    gameIds: {
      'risques-de-plongee',
      'gestion-des-gaz',
      'mission-dtr',
      'ordinateur-virtuel',
      'profil-de-plongee',
      'detective-des-incidents',
      'mission-rifap',
      'qui-peut-plonger-ou',
      'nitrox-challenge',
    },
  ),
  (
    title: 'Milieu marin',
    icon: Icons.waves_rounded,
    accent: PulseAccent.teal,
    gameIds: {'biologie-marine', 'ecoplongee'},
  ),
  (
    title: 'Missions plongée',
    icon: Icons.scuba_diving_outlined,
    accent: PulseAccent.blue,
    gameIds: {'mission-preparation', 'season-preparation'},
  ),
];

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
        final entries = snapshot.data!
            .where(
              (entry) =>
                  entry['prerequisiteId'] == null &&
                  academyDestinations.containsKey(entry['id']),
            )
            .toList();
        if (entries.isEmpty) {
          return const Text('Aucune activité disponible pour le moment.');
        }
        final groupedIds = _topics.expand((topic) => topic.gameIds).toSet();
        final other = entries
            .where((entry) => !groupedIds.contains(entry['id']))
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Thèmes à explorer',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 6),
            const Text('Ouvre un thème pour choisir une activité.'),
            const SizedBox(height: 14),
            for (final topic in _topics)
              if (entries.any((entry) => topic.gameIds.contains(entry['id'])))
                _AcademyTopic(
                  title: topic.title,
                  icon: topic.icon,
                  accent: topic.accent,
                  entries: entries
                      .where((entry) => topic.gameIds.contains(entry['id']))
                      .toList(),
                  onOpen: _open,
                ),
            if (other.isNotEmpty)
              _AcademyTopic(
                title: 'Autres activités',
                icon: Icons.apps_outlined,
                accent: PulseAccent.blue,
                entries: other,
                onOpen: _open,
              ),
          ],
        );
      },
    );
  }

  void _open(Json entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => academyDestinations[entry['id']]!(widget.clubId),
      ),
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
    required this.entries,
    required this.onOpen,
    required this.icon,
    required this.accent,
  });

  final String title;
  final List<Json> entries;
  final ValueChanged<Json> onOpen;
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
      margin: const EdgeInsets.only(bottom: 10),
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
        subtitle: Text(
          entries.length == 1 ? '1 activité' : '${entries.length} activités',
        ),
        expandedAlignment: AlignmentDirectional.centerStart.resolve(
          Directionality.of(context),
        ),
        children: [
          for (final entry in entries)
            ListTile(
              contentPadding: const EdgeInsetsDirectional.only(
                start: 4,
                end: 4,
              ),
              title: Text(entry['title']),
              subtitle: Text(entry['levels']),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onOpen(entry),
            ),
        ],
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
