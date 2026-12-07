import 'package:flutter/material.dart';
import 'academy_destinations.dart';
import 'academy_game_frame.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

class AcademyProgressPage extends StatefulWidget {
  const AcademyProgressPage({super.key, required this.clubId, this.api});
  final int clubId;
  final AcademyGameApi? api;

  @override
  State<AcademyProgressPage> createState() => _AcademyProgressPageState();
}

class _AcademyProgressPageState extends State<AcademyProgressPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  Json? progress;
  bool busy = true, failed = false, changedClub = false;
  int request = 0;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_clubChanged);
    _load();
  }

  void _clubChanged() => setState(() {
    changedClub = true;
    progress = null;
    request++;
  });

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_clubChanged);
    super.dispose();
  }

  Future<void> _load() async {
    if (changedClub) return;
    final current = ++request;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await api.progression();
      if (!mounted || current != request || changedClub) return;
      setState(() => progress = result);
    } catch (_) {
      if (mounted && current == request) setState(() => failed = true);
    } finally {
      if (mounted && current == request) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AcademyGameFrame(
    title: 'Ma progression',
    actions: [
      IconButton(
        tooltip: 'Actualiser',
        onPressed: busy || changedClub ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
    ],
    builder: (context) => changedClub
        ? const Center(
            child: Text('Le club actif a changé. Reviens à ton accueil.'),
          )
        : ListView(
            padding: PulseTheme.pagePadding,
            children: [
              if (busy)
                const LinearProgressIndicator(
                  semanticsLabel: 'Chargement de la progression',
                ),
              if (failed)
                OutlinedButton(
                  onPressed: _load,
                  child: const Text('Progression indisponible · Réessayer'),
                ),
              if (progress != null) ..._content(context, progress!),
            ],
          ),
  );

  Future<void> _open(Json activity) async {
    final destination = academyDestinations[activity['id']];
    if (destination == null || changedClub) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => destination(widget.clubId)));
    if (mounted && !changedClub) await _load();
  }

  List<Widget> _content(BuildContext context, Json data) {
    final theme = Theme.of(context);
    final assigned = Set<String>.from(data['assignedGameIds'] ?? const []);
    final activities = List<Json>.from(data['activities']);
    final reachable = activities.where(
      (a) => academyDestinations.containsKey(a['id']),
    );
    final pending = reachable.where(
      (a) => (a['completed'] as int) < (a['total'] as int),
    );
    final next =
        pending.where((a) => assigned.contains(a['id'])).firstOrNull ??
        pending.where((a) => (a['completed'] as int) > 0).firstOrNull ??
        pending.firstOrNull;
    final trophies = List<Json>.from(data['trophies']);
    final earned = trophies.where((trophy) => trophy['earned'] == true).length;
    final assignedActivities = activities.where(
      (activity) => activity != next && assigned.contains(activity['id']),
    );
    return [
      _ProgressOverview(
        xp: data['xp'],
        completed: data['completedExercises'],
        total: data['totalExercises'],
        activities: data['completedActivities'],
      ),
      if (next != null) ...[
        const SizedBox(height: 18),
        Text('Ta prochaine étape', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  next['title'],
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  assigned.contains(next['id'])
                      ? 'Activité proposée par ton club.'
                      : next['completed'] == 0
                      ? 'Une activité à découvrir.'
                      : '${next['total'] - next['completed']} exercices restent à réussir.',
                  style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _open(next),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    next['completed'] == 0
                        ? 'Commencer l’activité'
                        : 'Ouvrir l’activité',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      if (assignedActivities.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text('Activités affectées', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final activity in assignedActivities) _activity(context, activity),
      ],
      const SizedBox(height: 22),
      Text('Mes trophées', style: theme.textTheme.titleLarge),
      const SizedBox(height: 4),
      Text('$earned / ${trophies.length} obtenus'),
      const SizedBox(height: 8),
      for (final trophy in trophies)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: trophy['earned'] == true
              ? theme.colorScheme.primaryContainer
              : null,
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: Semantics(
              label: trophy['earned'] == true
                  ? 'Trophée obtenu'
                  : 'Trophée à débloquer',
              child: SizedBox(
                width: 44,
                height: 52,
                child: CustomPaint(
                  painter: _MedalPainter(
                    trophy['id'],
                    trophy['earned'] == true,
                  ),
                ),
              ),
            ),
            title: Text(trophy['title'], style: theme.textTheme.titleMedium),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trophy['description']),
                const SizedBox(height: 4),
                Text(trophy['earned'] == true ? 'Obtenu' : 'À débloquer'),
              ],
            ),
          ),
        ),
      const SizedBox(height: 16),
      Text('Mes activités', style: theme.textTheme.titleLarge),
      const SizedBox(height: 8),
      for (final game in activities) _activity(context, game),
      const SizedBox(height: 16),
      const AcademyGameLesson(
        title: 'Comment je gagne des XP ?',
        paragraphs: [
          'Une première réussite rapporte 10 XP dans ton club. Rejouer sert à consolider ce que tu as appris.',
          'Les trophées marquent des étapes dans Dive Academy. Les décisions prudentes comptent aussi dans les missions.',
        ],
      ),
    ];
  }

  Widget _activity(BuildContext context, Json activity) {
    final completed = activity['completed'] as int;
    final total = activity['total'] as int;
    final complete = total > 0 && completed >= total;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Icon(
          complete ? Icons.check_circle_outline : Icons.school_outlined,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(activity['title']),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$completed / $total exercices réussis'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: total > 0 ? (completed / total).clamp(0, 1).toDouble() : 0,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: academyDestinations.containsKey(activity['id'])
            ? () => _open(activity)
            : null,
      ),
    );
  }
}

class _ProgressOverview extends StatelessWidget {
  const _ProgressOverview({
    required this.xp,
    required this.completed,
    required this.total,
    required this.activities,
  });

  final int xp;
  final int completed;
  final int total;
  final int activities;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final value = total > 0 ? (completed / total).clamp(0, 1).toDouble() : 0.0;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 450);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xff10263f), Color(0xff234b69), Color(0xff423563)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 70,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: value),
                    duration: duration,
                    builder: (_, progress, _) => CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 6,
                      color: const Color(0xff82eddb),
                      backgroundColor: const Color(0xff456178),
                    ),
                  ),
                  const Icon(
                    Icons.workspace_premium_outlined,
                    color: Color(0xffa4fae8),
                    size: 31,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$xp XP',
                    style: text.headlineLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '$completed / $total exercices réussis',
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$activities ${activities == 1 ? 'activité terminée' : 'activités terminées'}',
                    style: const TextStyle(color: Color(0xffd5e7ee)),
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

// Original medal designs. The symbol and its written label identify each trophy.
class _MedalPainter extends CustomPainter {
  const _MedalPainter(this.id, this.earned);
  final String id;
  final bool earned;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 72);
    final color = earned ? const Color(0xff62e1ce) : const Color(0xff8093a7);
    final fill = Paint()..color = color.withValues(alpha: .18);
    canvas.drawPath(
      Path()
        ..moveTo(13, 36)
        ..lineTo(8, 70)
        ..lineTo(24, 62)
        ..lineTo(35, 70)
        ..lineTo(40, 36)
        ..close(),
      fill,
    );
    canvas.drawCircle(const Offset(32, 29), 26, fill);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(const Offset(32, 29), 24, stroke);
    if (id == 'prudence') {
      canvas.drawPath(
        Path()
          ..moveTo(32, 13)
          ..lineTo(45, 19)
          ..lineTo(43, 35)
          ..quadraticBezierTo(38, 42, 32, 46)
          ..quadraticBezierTo(23, 40, 21, 34)
          ..lineTo(19, 19)
          ..close(),
        stroke,
      );
      canvas.drawPath(
        Path()
          ..moveTo(25, 29)
          ..lineTo(30, 34)
          ..lineTo(39, 24),
        stroke,
      );
    } else if (id == 'exploration') {
      canvas.drawCircle(const Offset(32, 29), 15, stroke);
      canvas.drawPath(
        Path()
          ..moveTo(24, 37)
          ..lineTo(29, 24)
          ..lineTo(40, 21)
          ..lineTo(35, 34)
          ..close(),
        stroke,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(32, 12)
          ..lineTo(37, 23)
          ..lineTo(49, 25)
          ..lineTo(40, 33)
          ..lineTo(42, 45)
          ..lineTo(32, 39)
          ..lineTo(22, 45)
          ..lineTo(24, 33)
          ..lineTo(15, 25)
          ..lineTo(27, 23)
          ..close(),
        stroke,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MedalPainter oldDelegate) =>
      oldDelegate.id != id || oldDelegate.earned != earned;
}
