import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'breathing_animation.dart';
import 'academy_game_frame.dart';

class LungBallastPage extends StatefulWidget {
  const LungBallastPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;
  @override
  State<LungBallastPage> createState() => _LungBallastPageState();
}

class _LungBallastPageState extends State<LungBallastPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scroll = ScrollController();
  List<Json> questions = [];
  final feedback = <Json>[];
  int version = 0;
  int index = 0;
  String? selected;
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
      final board = await api.exerciseBoard('poumon-ballast');
      if (!mounted || changedClub) return;
      final data = exerciseItems(board, 'questions', widget.exerciseId);
      if (data.isEmpty) throw const FormatException('Exercice vide');
      questions = data;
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
      final result = await api.checkExercise('poumon-ballast', version, {
        'questionId': questions[index]['id'],
        'choice': selected,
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
  Widget build(BuildContext context) => AcademyGameFrame(
    title: 'Poumon ballast',
    builder: (context) => changedClub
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
        : _exercise(Theme.of(context)),
  );

  Widget _exercise(ThemeData theme) => ListView(
    controller: scroll,
    padding: PulseTheme.pagePadding,
    children: [
      const AcademyGameIntro(
        title: 'Observe le mouvement',
        description:
            'Regarde comment une ventilation naturelle et continue fait varier la position du plongeur fictif.',
      ),
      const SizedBox(height: 14),
      ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LinearProgressIndicator(
          value: feedback.length / questions.length,
          minHeight: 6,
          semanticsLabel: 'Questions vérifiées',
        ),
      ),
      const SizedBox(height: 12),
      if (index == questions.length) ...[
        Semantics(
          liveRegion: true,
          child: Text(
            "${feedback.where((f) => f['correct'] == true).length} / ${questions.length} réponses justes",
            style: theme.textTheme.titleLarge,
          ),
        ),
        for (final (i, answer) in feedback.indexed) ...[
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: Icon(
                answer['correct']
                    ? Icons.check_circle_outline
                    : Icons.info_outline,
                semanticLabel: answer['correct'] ? 'Juste' : 'À revoir',
              ),
              title: Text(questions[i]['prompt']),
              subtitle: Text(answer['explanation']),
            ),
          ),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => _advance(restart: true),
          child: const Text('Rejouer'),
        ),
      ] else ...[
        const BreathingAnimation(),
        const SizedBox(height: 12),
        Text(
          'Question ${index + 1} sur ${questions.length}',
          style: TextStyle(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (questions[index]['dialogue'] case final String context
            when context.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(context, style: theme.textTheme.bodyMedium),
          ),
        const SizedBox(height: 6),
        Text(questions[index]['prompt'], style: theme.textTheme.titleLarge),
        RadioGroup<String>(
          groupValue: selected,
          onChanged: (value) {
            if (!busy && !checked) {
              setState(() => selected = value);
            }
          },
          child: Column(
            children: [
              for (final option in List<Json>.from(questions[index]['options']))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Card(
                    color: selected == option['id']
                        ? theme.colorScheme.primaryContainer
                        : null,
                    child: RadioListTile<String>(
                      value: option['id'],
                      title: Text(option['label']),
                      enabled: !busy && !checked,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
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
                  feedback.last['correct'] ? 'Bonne réponse' : 'À revoir',
                ),
                subtitle: Text(feedback.last['explanation']),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _advance,
            child: Text(
              index + 1 == questions.length ? 'Voir mon bilan' : 'Continuer',
            ),
          ),
        ] else
          FilledButton(
            onPressed: busy || selected == null ? null : _check,
            child: Text(busy ? 'Vérification…' : 'Vérifier'),
          ),
      ],
      const SizedBox(height: 12),
      const AcademyGameLesson(
        title: 'Comprendre le poumon ballast',
        paragraphs: [
          'Le volume pulmonaire augmente à l’inspiration et diminue à l’expiration. Dans la scène, cette variation fait légèrement osciller le plongeur autour du même repère.',
          'Le gilet et le lestage participent aussi à la flottabilité. La jauge et le cycle sont illustratifs. En plongée, la ventilation reste naturelle et continue.',
        ],
      ),
      const SizedBox(height: 12),
      Text(
        'Simulation fictive en cours de validation pédagogique.',
        style: theme.textTheme.bodySmall,
      ),
    ],
  );
}
