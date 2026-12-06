import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/pulse_theme.dart';
import 'academy_progress_page.dart';
import 'academy_reviews_page.dart';
import 'academy_destinations.dart';
import 'equipment_page.dart';
import 'instrument_page.dart';
import '../../../core/widgets/pulse_page_header.dart';
import '../../context/cubit/context_cubit.dart';
import '../../context/cubit/context_state.dart';
import '../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../notifications/presentation/pages/club_alerts_pages.dart';

class DiveAcademyPage extends StatelessWidget {
  const DiveAcademyPage({super.key, this.alerts});

  static const path = '/dive-academy';

  final ClubAlertsCubit? alerts;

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
  const _AcademyHome({required this.clubId});
  final int clubId;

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
              Card(
                child: ListTile(
                  leading: const Icon(Icons.waves_outlined),
                  title: const Text('Première plongée de saison'),
                  subtitle: const Text(
                    'Mission plongée · Reprendre ses repères · N3',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['season-preparation']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: const Text('Mission plongée · Préparation'),
                  subtitle: const Text('L’épave mystérieuse · N3'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['mission-preparation']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.eco_outlined),
                  title: const Text('Écoplongée'),
                  subtitle: const Text(
                    'Scènes et comportements · Tous niveaux',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['ecoplongee']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.water_outlined),
                  title: const Text('Biologie marine'),
                  subtitle: const Text(
                    'Reconnaissance et habitats · Tous niveaux',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['biologie-marine']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.science_outlined),
                  title: const Text('Nitrox Challenge'),
                  subtitle: const Text('Mélanges et calculs fictifs · Nitrox'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['nitrox-challenge']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.policy_outlined),
                  title: const Text('Qui peut plonger où ?'),
                  subtitle: const Text(
                    'Aptitudes et cadre français · Tous niveaux',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['qui-peut-plonger-ou']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.medical_services_outlined),
                  title: const Text('Mission RIFAP'),
                  subtitle: const Text('Organisation du secours · N2–N4'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['mission-rifap']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.manage_search_rounded),
                  title: const Text('Détective des incidents'),
                  subtitle: const Text('Enquêtes à embranchements · N2–N4'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['detective-des-incidents']!(
                            clubId,
                          ),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.science_outlined),
                  title: const Text('Les lois physiques'),
                  subtitle: const Text(
                    'Quatre expériences interactives · Tous niveaux',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['laboratoire-physique']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: const Text('Mission orientation'),
                  subtitle: const Text('Carte et compas fictifs · N2–N3'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['mission-orientation']!(clubId),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.forum_outlined),
                  title: const Text('Ma palanquée'),
                  subtitle: const Text('Dialogue avec tes équipiers · N2–N4'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['ma-palanquee']!(clubId),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.gesture),
                  title: const Text('Les signes de plongée'),
                  subtitle: const Text('Relie les gestes à leur signification'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['signes-de-plongee']!(clubId),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.format_list_numbered_rounded),
                  title: const Text('Organise ton briefing'),
                  subtitle: const Text('Classe les sujets à aborder · N2–N4'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['briefing-de-plongee']!(clubId),
                    ),
                  ),
                ),
              ),
              for (final game in EquipmentGame.values) ...[
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: Icon(game.icon),
                    title: Text(game.title),
                    subtitle: Text(game.subtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => academyDestinations[game.id]!(clubId),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.rule_folder_outlined),
                  title: const Text('Classe les risques'),
                  subtitle: const Text(
                    'Repère les facteurs de risque et décide avec l’équipe',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['risques-de-plongee']!(clubId),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.calculate_outlined),
                  title: const Text('Gestion des gaz'),
                  subtitle: const Text('Calcule la consommation · N2–N3'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['gestion-des-gaz']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.show_chart),
                  title: const Text('Profil de plongée'),
                  subtitle: const Text('Déplace les points du profil fictif'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['profil-de-plongee']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.scuba_diving),
                  title: const Text('Maîtrise ton gilet'),
                  subtitle: const Text('Observe la flottabilité · N1–N2'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['maitrise-ton-gilet']!(clubId),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.air),
                  title: const Text('Poumon ballast'),
                  subtitle: const Text(
                    'Observe une respiration normale · N1–N2',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          academyDestinations['poumon-ballast']!(clubId),
                    ),
                  ),
                ),
              ),
              for (final game in InstrumentGame.values) ...[
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: Icon(
                      game == InstrumentGame.dtr
                          ? Icons.timeline
                          : Icons.watch_outlined,
                    ),
                    title: Text(game.title),
                    subtitle: Text(game.subtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => academyDestinations[game.id]!(clubId),
                      ),
                    ),
                  ),
                ),
              ],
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
