import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'mission_immersion_page.dart';

class MissionPreparationPage extends StatefulWidget {
  const MissionPreparationPage({
    super.key,
    required this.clubId,
    this.api,
    this.season = false,
    this.forImmersion = false,
  });
  final int clubId;
  final bool season;
  final bool forImmersion;
  final AcademyGameApi? api;
  @override
  State<MissionPreparationPage> createState() => _MissionPreparationPageState();
}

class _MissionPreparationPageState extends State<MissionPreparationPage> {
  String get game =>
      widget.season ? 'season-preparation' : 'mission-preparation';
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scroll = ScrollController();
  Json? board, scene;
  List<String> path = [];
  List<Json> decisions = [];
  String? selected, outcome, plan;
  bool busy = true, failed = false, changedClub = false;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_clubChanged);
    _load();
  }

  void _clubChanged() => setState(() => changedClub = true);
  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_clubChanged);
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final value = await api.exerciseBoard(game);
      if (!mounted || changedClub) return;
      if (value['schemaVersion'] != 1 || value['opening'] == null) {
        throw const FormatException();
      }
      setState(() {
        board = value;
        scene = value['opening'];
      });
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _restart() {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      scene = board!['opening'];
      path = [];
      decisions = [];
      selected = null;
      outcome = null;
      plan = null;
      failed = false;
    });
  }

  Future<void> _choose() async {
    if (busy || changedClub || selected == null) return;
    final nextPath = [...path, selected!];
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final value = await api.checkExercise(game, board!['contentVersion'], {
        'path': nextPath,
        if (widget.forImmersion) 'forImmersion': true,
      });
      if (!mounted || changedClub) return;
      final history = List<Json>.from(value['decisions']);
      final Json? next = value['scene'];
      final String? end = value['outcome'];
      if (history.length != nextPath.length ||
          (next == null &&
              !['PREPARED', 'POSTPONED', 'REVIEW'].contains(end))) {
        throw const FormatException();
      }
      if (scroll.hasClients) scroll.jumpTo(0);
      setState(() {
        path = nextPath;
        decisions = history;
        scene = next;
        outcome = end;
        plan = value['plan'];
        selected = null;
      });
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _source() async {
    try {
      if (!await launchUrl(
        Uri.parse(board!['source']['url']),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('unavailable');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Source indisponible. Réessaie plus tard.'),
          ),
        );
      }
    }
  }

  Widget _feedback(Json entry) => Card(
    child: ListTile(
      leading: Icon(
        entry['prudent'] == true
            ? Icons.check_circle_outline
            : Icons.lightbulb_outline,
        color: entry['prudent'] == true ? const Color(0xff00a99b) : null,
        semanticLabel: entry['prudent'] == true
            ? 'Décision prudente'
            : 'À revoir',
      ),
      title: Text(entry['choice']),
      subtitle: Text(entry['explanation']),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final base = PulseTheme.build(Theme.of(context).brightness);
    final theme = base.copyWith(
      textTheme: base.textTheme.copyWith(
        headlineMedium: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: base.colorScheme.onSurface,
        ),
        headlineSmall: TextStyle(
          fontSize: 25,
          fontWeight: FontWeight.w700,
          color: base.colorScheme.onSurface,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: base.colorScheme.onSurface,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: base.colorScheme.onSurface,
        ),
        bodyMedium: TextStyle(
          fontSize: 16,
          height: 1.45,
          color: base.colorScheme.onSurface,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          height: 1.4,
          color: base.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    final heading = switch (outcome) {
      'PREPARED' => 'Préparation partagée',
      'POSTPONED' => 'Un report prudent',
      _ => 'Reprenons la préparation',
    };
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Mission plongée')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: changedClub
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : board == null
                  ? (busy
                        ? const CircularProgressIndicator(
                            semanticsLabel: 'Chargement de la mission',
                          )
                        : TextButton(
                            onPressed: _load,
                            child: const Text(
                              'Mission indisponible · Réessayer',
                            ),
                          ))
                  : ListView(
                      controller: scroll,
                      padding: PulseTheme.pagePadding,
                      children: [
                        Text(
                          'DIVE ACADEMY · N3',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          board!['title'],
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          scene == null
                              ? 'Carnet de préparation · bilan'
                              : 'Préparation · ${scene!['step']} sur 6',
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: scene == null ? 1 : (scene!['step'] - 1) / 6,
                          semanticsLabel: 'Étapes de préparation',
                        ),
                        const SizedBox(height: 16),
                        _WreckIllustration(season: widget.season),
                        const SizedBox(height: 12),
                        if (scene != null) ...[
                          if (decisions.isNotEmpty) _feedback(decisions.last),
                          Semantics(
                            liveRegion: true,
                            header: true,
                            child: Text(
                              scene!['title'],
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        child: Text(
                                          (scene!['speaker'] as String)
                                              .substring(0, 1),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          scene!['speaker'],
                                          style: theme.textTheme.titleMedium,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(scene!['clue']),
                                ],
                              ),
                            ),
                          ),
                          RadioGroup<String>(
                            groupValue: selected,
                            onChanged: (v) {
                              if (!busy) setState(() => selected = v);
                            },
                            child: Column(
                              children: [
                                for (final option in List<Json>.from(
                                  scene!['options'],
                                ))
                                  Card(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: BorderSide(
                                        color: selected == option['id']
                                            ? theme.colorScheme.primary
                                            : theme.dividerColor,
                                        width: selected == option['id'] ? 2 : 1,
                                      ),
                                    ),
                                    child: RadioListTile<String>(
                                      value: option['id'],
                                      title: Text(option['label']),
                                      enabled: !busy,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (failed)
                            const Text(
                              'Vérification indisponible. Ta décision est conservée.',
                            ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: busy || selected == null
                                ? null
                                : _choose,
                            child: Text(
                              busy ? 'Vérification…' : 'Confirmer ma décision',
                            ),
                          ),
                        ] else ...[
                          Semantics(
                            liveRegion: true,
                            header: true,
                            child: Text(
                              heading,
                              style: theme.textTheme.headlineSmall,
                            ),
                          ),
                          Text(
                            outcome == 'PREPARED'
                                ? 'Le projet est partagé avec le DP. La palanquée peut commencer l’immersion fictive.'
                                : outcome == 'POSTPONED'
                                ? 'L’équipe reporte la sortie avec le DP. Prendre cette décision fait partie d’une préparation réussie.'
                                : 'Relis les conséquences de tes choix, puis explore une autre préparation.',
                          ),
                          if (plan != null)
                            Card(
                              child: ListTile(
                                leading: const Icon(Icons.map_outlined),
                                title: const Text('Plan retenu'),
                                subtitle: Text(plan!),
                              ),
                            ),
                          if (outcome == 'PREPARED')
                            FilledButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => MissionImmersionPage(
                                    api: api,
                                    season: widget.season,
                                    preparation: List.unmodifiable(path),
                                    preparationVersion:
                                        board!['contentVersion'],
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.scuba_diving),
                              label: const Text('Commencer l’immersion'),
                            ),
                          for (final decision in decisions) _feedback(decision),
                          FilledButton.icon(
                            onPressed: _restart,
                            icon: const Icon(Icons.replay),
                            label: const Text('Rejouer la préparation'),
                          ),
                        ],
                        const SizedBox(height: 16),
                        ExpansionTile(
                          title: const Text('Dossier du DP et équipiers'),
                          initiallyExpanded: path.isEmpty,
                          children: [
                            Text(board!['context']),
                            for (final instruction in List<String>.from(
                              board!['instructions'],
                            ))
                              ListTile(
                                leading: const Icon(Icons.fact_check_outlined),
                                title: Text(instruction),
                              ),
                            for (final crew in List<Json>.from(board!['crew']))
                              ListTile(
                                leading: CircleAvatar(
                                  child: Text((crew['name'] as String)[0]),
                                ),
                                title: Text(
                                  '${crew['name']} · ${crew['level']}',
                                ),
                                subtitle: Text(crew['recentDive']),
                              ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: _source,
                          icon: const Icon(Icons.open_in_new),
                          label: Text(board!['source']['title']),
                        ),
                        Text(
                          board!['source']['version'],
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Recette locale · Données fictives · Validation pédagogique en attente.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WreckIllustration extends StatelessWidget {
  const _WreckIllustration({required this.season});
  final bool season;
  @override
  Widget build(BuildContext context) => Semantics(
    label: season
        ? 'Site fictif de l’Anse des Pins et parcours abrité'
        : 'Illustration du site fictif, une épave dans une zone abritée',
    image: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: 170,
        width: double.infinity,
        child: CustomPaint(painter: _WreckPainter(season)),
      ),
    ),
  );
}

// Original vector scenery, rendered without image downloads or bitmap decoding.
class _WreckPainter extends CustomPainter {
  const _WreckPainter(this.season);
  final bool season;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 600, size.height / 170);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 600, 170),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff176c80), Color(0xff0a253c)],
        ).createShader(const Rect.fromLTWH(0, 0, 600, 170)),
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawPath(
        Path()
          ..moveTo(90.0 + i * 95, 0)
          ..lineTo(250.0 + i * 90, 150)
          ..lineTo(180.0 + i * 90, 150)
          ..close(),
        Paint()..color = const Color(0xff89e4de).withValues(alpha: .05),
      );
    }
    final ground = Path()
      ..moveTo(0, 145)
      ..quadraticBezierTo(130, 105, 230, 150)
      ..quadraticBezierTo(410, 122, 600, 147)
      ..lineTo(600, 170)
      ..lineTo(0, 170)
      ..close();
    canvas.drawPath(ground, Paint()..color = const Color(0xff123e4b));
    if (season) {
      final rock = Paint()..color = const Color(0xff417e83);
      for (var i = 0; i < 4; i++) {
        canvas.drawOval(
          Rect.fromLTWH(300.0 + i * 58, 112 - i * 5.0, 68, 34),
          rock,
        );
      }
    } else {
      final hull = Path()
        ..moveTo(300, 118)
        ..lineTo(470, 118)
        ..lineTo(440, 145)
        ..lineTo(314, 145)
        ..close();
      final ink = Paint()
        ..color = const Color(0xff7faeb3)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawPath(hull, Paint()..color = const Color(0xff375e6d));
      canvas.drawPath(hull, ink);
      canvas.drawRect(
        const Rect.fromLTWH(351, 87, 56, 31),
        Paint()..color = const Color(0xff436b78),
      );
      canvas.drawRect(const Rect.fromLTWH(351, 87, 56, 31), ink);
      canvas.drawLine(const Offset(380, 87), const Offset(380, 64), ink);
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(335.0 + i * 32, 130),
          4,
          Paint()..color = const Color(0xff102f43),
        );
      }
    }
    final ink = Paint()..style = PaintingStyle.stroke;
    ink.color = const Color(0xff5bdbc5);
    final route = Path()
      ..moveTo(80, 45)
      ..quadraticBezierTo(130, 80, 175, 73)
      ..quadraticBezierTo(230, 66, 270, 110);
    canvas.drawPath(route, ink);
    canvas.drawCircle(const Offset(80, 45), 6, Paint()..color = ink.color);
    canvas.drawCircle(const Offset(270, 110), 5, Paint()..color = ink.color);
    for (var i = 0; i < 7; i++) {
      final x = 25.0 + i * 77;
      canvas.drawPath(
        Path()
          ..moveTo(x, 168)
          ..quadraticBezierTo(x - 10, 135, x + 7, 152)
          ..quadraticBezierTo(x + 15, 160, x + 13, 165),
        ink..strokeWidth = 3,
      );
    }
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(510 + math.sin(i) * 12, 35 + i * 17.0),
        2 + i * .7,
        ink
          ..strokeWidth = 1
          ..color = const Color(0xff83c5d2).withValues(alpha: .35),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WreckPainter oldDelegate) => oldDelegate.season != season;
}
