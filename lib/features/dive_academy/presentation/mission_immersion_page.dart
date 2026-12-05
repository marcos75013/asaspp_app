import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

class MissionImmersionPage extends StatefulWidget {
  const MissionImmersionPage({
    super.key,
    required this.api,
    this.season = false,
    required this.preparation,
    required this.preparationVersion,
  });
  final AcademyGameApi api;
  final bool season;
  final List<String> preparation;
  final int preparationVersion;
  @override
  State<MissionImmersionPage> createState() => _MissionImmersionPageState();
}

class _MissionImmersionPageState extends State<MissionImmersionPage> {
  List<String> path = [];
  Json? result;
  bool busy = false, changedClub = false;
  List<String>? retry;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_clubChanged);
    _load([]);
  }

  void _clubChanged() => setState(() => changedClub = true);
  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_clubChanged);
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load(List<String> next) async {
    if (busy || changedClub) return;
    setState(() {
      busy = true;
      retry = null;
    });
    try {
      final state = await widget.api.checkExercise(
        widget.season ? 'season-immersion' : 'mission-immersion',
        1,
        {
          'preparationVersion': widget.preparationVersion,
          'preparationPath': widget.preparation,
          'path': next,
        },
      );
      if (!mounted || changedClub) return;
      if (scroll.hasClients) scroll.jumpTo(0);
      setState(() {
        result = state;
        path = next;
      });
    } catch (_) {
      if (mounted) setState(() => retry = next);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final Json? scene = result?['scene'];
    final journal = List<Json>.from(result?['journal'] ?? []);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.season
                ? 'Première plongée de saison'
                : 'L’épave mystérieuse',
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: changedClub
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : ListView(
                      controller: scroll,
                      padding: PulseTheme.pagePadding,
                      children: [
                        if (busy)
                          const LinearProgressIndicator(
                            semanticsLabel: 'Chargement de la scène',
                          ),
                        if (retry != null)
                          OutlinedButton.icon(
                            onPressed: () => _load(retry!),
                            icon: const Icon(Icons.refresh),
                            label: const Text(
                              'Connexion interrompue · Réessayer',
                            ),
                          ),
                        if (result != null) ...[
                          Text(
                            scene == null
                                ? 'Débriefing de la palanquée'
                                : scene['title'],
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 26,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(result!['plan']),
                          const SizedBox(height: 14),
                          if (scene != null) ...[
                            _DivePanel(scene: scene, season: widget.season),
                            const SizedBox(height: 14),
                            if (journal.isNotEmpty)
                              Text(journal.last['consequence']),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    scene['event'],
                                    style: const TextStyle(
                                      fontSize: 18,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            for (final option in List<Json>.from(
                              scene['options'],
                            ))
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.all(16),
                                  ),
                                  onPressed: busy
                                      ? null
                                      : () => _load([...path, option['id']]),
                                  child: Text(
                                    option['label'],
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                          ] else ...[
                            Text(
                              switch (result!['outcome']) {
                                'REVIEW' => 'Décision à revoir',
                                'INTERRUPTED' => 'Interruption prudente',
                                _ => 'Retour de la palanquée confirmé',
                              },
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                            for (final note in journal)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        note['phase'],
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(note['decision']),
                                      const SizedBox(height: 6),
                                      Text(note['consequence']),
                                      if (note['revision'] != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: Text(
                                            'À réviser · ${note['revision']}',
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            FilledButton.icon(
                              onPressed: busy ? null : () => _load([]),
                              icon: const Icon(Icons.replay),
                              label: const Text('Rejouer avec ce plan'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Revenir à la préparation'),
                            ),
                          ],
                          const SizedBox(height: 12),
                          const Text(
                            'Données fictives · Revue pédagogique en attente.',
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

class _DivePanel extends StatelessWidget {
  const _DivePanel({required this.scene, required this.season});
  final bool season;
  final Json scene;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: ColoredBox(
      color: const Color(0xff103748),
      child: Column(
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: double.infinity,
              height: 130,
              child: CustomPaint(painter: _SitePainter(scene['depth'], season)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white, fontSize: 16),
              child: Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  Text('Profondeur ${scene['depth']} m'),
                  Text('Temps ${scene['minutes']} min'),
                  Text('Pression mini ${scene['lowestPressure']} bar'),
                  Text('Repère · ${scene['landmark']}'),
                  if (scene['heading'] != null)
                    Text('Compas · ${scene['heading']}°'),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// A cross section of the fictional site. The three divers move together at the scripted depth.
class _SitePainter extends CustomPainter {
  const _SitePainter(this.depth, this.season);
  final bool season;
  final int depth;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 400, size.height / 130);
    const sea = Rect.fromLTWH(0, 0, 400, 130);
    final brush = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xff18798b), Color(0xff0a2439)],
      ).createShader(sea);
    canvas.drawRect(sea, brush);
    brush.shader = null;
    canvas.drawLine(
      const Offset(90, 14),
      const Offset(90, 116),
      brush
        ..color = const Color(0xff83bbc1)
        ..strokeWidth = 2,
    );
    canvas.drawPath(
      Path()
        ..moveTo(56, 8)
        ..lineTo(112, 8)
        ..lineTo(101, 18)
        ..lineTo(66, 18)
        ..close(),
      brush..color = const Color(0xffffd18a),
    );
    if (season) {
      for (var i = 0; i < 4; i++) {
        canvas.drawOval(
          Rect.fromLTWH(240.0 + i * 35, 95 - i * 3.0, 45, 28),
          brush..color = const Color(0xff417e83),
        );
      }
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(250, 102)
          ..lineTo(362, 96)
          ..lineTo(345, 117)
          ..lineTo(263, 120)
          ..close(),
        brush..color = const Color(0xff6a969d),
      );
      canvas.drawRect(const Rect.fromLTWH(285, 84, 38, 17), brush);
    }
    canvas.drawPath(
      Path()
        ..moveTo(0, 114)
        ..quadraticBezierTo(80, 100, 169, 121)
        ..quadraticBezierTo(242, 111, 316, 117)
        ..lineTo(400, 110)
        ..lineTo(400, 130)
        ..lineTo(0, 130)
        ..close(),
      brush..color = const Color(0xff184751),
    );
    for (var i = 0; i < 3; i++) {
      if (depth == 0) {
        final x = 70.0 + 13 * i;
        canvas.drawCircle(
          Offset(x, 3),
          2.5,
          brush..color = const Color(0xfff8ca9e),
        );
        canvas.drawRect(
          Rect.fromLTWH(x - 3, 5, 6, 3),
          brush..color = const Color(0xff6ce3d0),
        );
        continue;
      }
      final x = 115.0 + i * 35, y = 18.0 + depth * 3.7 + (i.isOdd ? 5 : 0);
      canvas.drawOval(
        Rect.fromLTWH(x, y, 17, 7),
        brush..color = const Color(0xff6ce3d0),
      );
      canvas.drawCircle(
        Offset(x + 20, y + 1),
        4,
        brush..color = const Color(0xfff8ca9e),
      );
      canvas.drawLine(
        Offset(x + 2, y + 4),
        Offset(x - 10, y + 8),
        brush
          ..color = const Color(0xff95bcff)
          ..strokeWidth = 3,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SitePainter oldDelegate) =>
      oldDelegate.depth != depth || oldDelegate.season != season;
}
