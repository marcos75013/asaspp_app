import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'orientation_scene.dart';

class OrientationPage extends StatefulWidget {
  const OrientationPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;
  @override
  State<OrientationPage> createState() => _OrientationPageState();
}

class _OrientationPageState extends State<OrientationPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scroll = ScrollController();
  List<Json> questions = [];
  final feedback = <Json>[];
  int version = 0;
  int index = 0;
  int? selected;
  List<Json> points = [];
  String contextText = "";
  bool busy = true;
  bool failed = false;
  bool changedClub = false;
  bool get checked => feedback.length > index;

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
      final board = await api.exerciseBoard('mission-orientation');
      if (!mounted || changedClub) return;
      final data = exerciseItems(board, 'questions', widget.exerciseId);
      if (data.isEmpty) throw const FormatException('Exercice vide');
      questions = data;
      points = List<Json>.from(board['points']);
      contextText = board['context'];
      version = board['contentVersion'];
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _check() async {
    if (busy || checked || selected == null || changedClub) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await api.checkExercise('mission-orientation', version, {
        'questionId': questions[index]['id'],
        'heading': selected,
      });
      if (mounted && !changedClub) feedback.add(result);
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _advance({bool restart = false}) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      if (restart) feedback.clear();
      index = restart ? 0 : index + 1;
      selected = null;
      failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Mission orientation')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: changedClub
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : questions.isEmpty
                  ? (busy
                        ? const CircularProgressIndicator(
                            semanticsLabel: 'Chargement du jeu',
                          )
                        : TextButton(
                            onPressed: _load,
                            child: const Text('Jeu indisponible · Réessayer'),
                          ))
                  : ListView(
                      controller: scroll,
                      padding: PulseTheme.pagePadding,
                      children: [
                        const Text('DÉMO LOCALE · N2–N3'),
                        const SizedBox(height: 8),
                        const Text(
                          'Retrouve tes repères',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(contextText),
                        const SizedBox(height: 14),
                        if (index == questions.length) ...[
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              "${feedback.where((f) => f['correct'] == true).length} / ${questions.length} réponses justes",
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          for (final (i, answer) in feedback.indexed)
                            Card(
                              child: ListTile(
                                leading: Icon(
                                  answer['correct']
                                      ? Icons.check_circle_outline
                                      : Icons.info_outline,
                                  semanticLabel: answer['correct']
                                      ? 'Juste'
                                      : 'À revoir',
                                ),
                                title: Text(questions[i]['prompt']),
                                subtitle: Text(answer['explanation']),
                              ),
                            ),
                          FilledButton(
                            onPressed: () => _advance(restart: true),
                            child: const Text('Rejouer'),
                          ),
                        ] else ...[
                          OrientationScene(
                            points: points,
                            leg: questions[index],
                            heading: selected ?? 0,
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: feedback.length / questions.length,
                            semanticsLabel: 'Questions vérifiées',
                          ),
                          const SizedBox(height: 10),
                          Text('Question ${index + 1} sur ${questions.length}'),
                          Text(
                            questions[index]['prompt'],
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            selected == null
                                ? 'Choisis un cap'
                                : 'Cap choisi : $selected°',
                            style: theme.textTheme.titleLarge,
                          ),
                          Slider(
                            value: (selected ?? 0).toDouble(),
                            min: 0,
                            max: 359,
                            divisions: 359,
                            label: '${selected ?? 0}°',
                            semanticFormatterCallback: (v) =>
                                '${v.round()} degrés',
                            onChanged: busy || checked
                                ? null
                                : (v) => setState(() => selected = v.round()),
                          ),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            children: [
                              for (final delta in [-5, 5])
                                OutlinedButton(
                                  onPressed: busy || checked
                                      ? null
                                      : () => setState(
                                          () => selected =
                                              ((selected ?? 0) + delta) % 360,
                                        ),
                                  child: Text(delta < 0 ? '−5°' : '+5°'),
                                ),
                              for (final direction in const [
                                ('Nord', 0),
                                ('Est', 90),
                                ('Sud', 180),
                                ('Ouest', 270),
                              ])
                                OutlinedButton(
                                  onPressed: busy || checked
                                      ? null
                                      : () => setState(
                                          () => selected = direction.$2,
                                        ),
                                  child: Text(direction.$1),
                                ),
                            ],
                          ),
                          if (failed)
                            const Text(
                              'Vérification indisponible. Ta sélection est conservée. Réessaie.',
                            ),
                          if (checked) ...[
                            Semantics(
                              liveRegion: true,
                              child: Card(
                                child: ListTile(
                                  title: Text(
                                    feedback.last['correct']
                                        ? 'Bonne réponse'
                                        : 'À revoir',
                                  ),
                                  subtitle: Text(feedback.last['explanation']),
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: _advance,
                              child: Text(
                                index + 1 == questions.length
                                    ? 'Voir mon bilan'
                                    : 'Continuer',
                              ),
                            ),
                          ] else
                            FilledButton(
                              onPressed: busy || selected == null
                                  ? null
                                  : _check,
                              child: Text(busy ? 'Vérification…' : 'Vérifier'),
                            ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          'Carte et compas fictifs, sans capteur du téléphone. Exercice en cours de validation pédagogique ; à pratiquer avec un moniteur.',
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
