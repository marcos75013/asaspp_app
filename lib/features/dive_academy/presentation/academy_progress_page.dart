import 'package:flutter/material.dart';
import 'academy_destinations.dart';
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
  Widget build(BuildContext context) => Theme(
    data: PulseTheme.build(Theme.of(context).brightness),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Ma progression'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: busy || changedClub ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: changedClub
                ? const Text('Le club actif a changé. Reviens à ton accueil.')
                : ListView(
                    padding: PulseTheme.pagePadding,
                    children: [
                      if (busy)
                        const LinearProgressIndicator(
                          semanticsLabel: 'Chargement de la progression',
                        ),
                      if (failed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: OutlinedButton(
                            onPressed: _load,
                            child: const Text(
                              'Progression indisponible · Réessayer',
                            ),
                          ),
                        ),
                      if (progress != null) ..._content(progress!),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(Json data) {
    final completed = data['completedExercises'] as int;
    final total = data['totalExercises'] as int;
    final assigned = Set<String>.from(data['assignedGameIds'] ?? const []);
    final activities = List<Json>.from(data['activities']);
    return [
      if (assigned.isNotEmpty) ...[
        Text(
          'Activités affectées',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final activity in activities.where(
          (a) => assigned.contains(a['id']),
        ))
          Card(
            child: ListTile(
              title: Text(activity['title']),
              subtitle: Text(
                "${activity['completed']} / ${activity['total']} exercices réussis",
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: academyDestinations.containsKey(activity['id'])
                  ? () async {
                      final destination = academyDestinations[activity['id']]!;
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => destination(widget.clubId),
                        ),
                      );
                      if (mounted && !changedClub) await _load();
                    }
                  : null,
            ),
          ),
      ],
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DIVE ACADEMY',
                style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                "${data['xp']} XP",
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text('$completed / $total exercices réussis'),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: total == 0 ? 0 : completed / total,
                semanticsLabel: 'Exercices réussis',
              ),
              const SizedBox(height: 12),
              Text("${data['completedActivities']} activités complétées"),
            ],
          ),
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Chaque exercice réussi rapporte 10 XP une seule fois dans ce club. '
          'Tu peux rejouer et corriger tes erreurs. Reporter ou interrompre prudemment une mission compte aussi.',
        ),
      ),
      const Text(
        'Mes trophées',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
      ),
      for (final trophy in List<Json>.from(data['trophies']))
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Semantics(
                  label: trophy['earned'] == true
                      ? 'Trophée obtenu'
                      : 'Trophée à débloquer',
                  child: SizedBox(
                    width: 64,
                    height: 72,
                    child: CustomPaint(
                      painter: _MedalPainter(
                        trophy['id'],
                        trophy['earned'] == true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trophy['title'],
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(trophy['description']),
                      const SizedBox(height: 4),
                      Text(trophy['earned'] == true ? 'Obtenu' : 'À débloquer'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 20),
      const Text(
        'Mes activités',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
      ),
      for (final game in List<Json>.from(data['activities']))
        ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          title: Text(game['title']),
          subtitle: Text(
            "${game['completed']} / ${game['total']} exercices réussis",
          ),
          trailing: game['completed'] == game['total']
              ? const Icon(
                  Icons.check_circle_outline,
                  semanticLabel: 'Activité complétée',
                )
              : null,
        ),
      const SizedBox(height: 16),
      const Text(
        'Progression personnelle de recette · Les XP et trophées ne valent pas une qualification de plongée.',
      ),
    ];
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
