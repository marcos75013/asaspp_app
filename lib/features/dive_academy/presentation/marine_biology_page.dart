import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_game_frame.dart';
import 'marine_figure.dart';
import 'marine_memory.dart';
import 'marine_photo_credits.dart';
import 'package:url_launcher/url_launcher.dart';

class MarineBiologyPage extends StatefulWidget {
  const MarineBiologyPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;
  @override
  State<MarineBiologyPage> createState() => _MarineBiologyPageState();
}

class _MarineBiologyPageState extends State<MarineBiologyPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scroll = ScrollController();
  List<Json> allQuestions = [];
  List<String> memory = [];
  String mode = 'reconnaissance';
  List<Json> get questions =>
      allQuestions.where((q) => q['mode'] == mode).toList();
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
      final board = await api.exerciseBoard('biologie-marine');
      if (!mounted || changedClub) return;
      final data = exerciseItems(board, 'questions', widget.exerciseId);
      if (data.isEmpty) throw const FormatException('Exercice vide');
      allQuestions = data;
      if (widget.exerciseId != null) mode = data.single['mode'];
      memory = List<String>.from(board['memory']);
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
      final result = await api.checkExercise('biologie-marine', version, {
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
    title: "Biologie marine",
    builder: (context) => _content(context, Theme.of(context)),
  );

  Widget _content(BuildContext context, ThemeData theme) => changedClub
      ? const Text('Le club actif a changé. Reviens à ton accueil.')
      : allQuestions.isEmpty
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
            const AcademyGameIntro(
              title: 'Qui se cache ici ?',
              level: 'TOUS NIVEAUX',
              description:
                  'Observe les formes et leurs indices, puis consulte la fiche de correction.',
            ),
            const SizedBox(height: 14),
            if (widget.exerciseId == null)
              Wrap(
                spacing: 8,
                children: [
                  for (final item in const {
                    'reconnaissance': 'Reconnaissance',
                    'habitats': 'Habitats',
                    'protection': 'Protection',
                    'memory': 'Memory',
                  }.entries)
                    ChoiceChip(
                      label: Text(item.value),
                      selected: mode == item.key,
                      onSelected: busy
                          ? null
                          : (_) => setState(() {
                              mode = item.key;
                              index = 0;
                              feedback.clear();
                              selected = null;
                              failed = false;
                            }),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            if (mode == 'memory')
              MarineMemory(figures: memory)
            else if (index == questions.length) ...[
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
                      semanticLabel: answer['correct'] ? 'Juste' : 'À revoir',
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
              MarineFigure(
                figure: questions[index]['figure'],
                description: questions[index]['clue'],
              ),
              const SizedBox(height: 10),
              Text(questions[index]['clue']),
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
              RadioGroup<String>(
                groupValue: selected,
                onChanged: (value) {
                  if (!busy && !checked) {
                    setState(() => selected = value);
                  }
                },
                child: Column(
                  children: [
                    for (final option in List<Json>.from(
                      questions[index]['options'],
                    ))
                      Card(
                        color: selected == option['id']
                            ? theme.colorScheme.primaryContainer
                            : null,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: RadioListTile<String>(
                          value: option['id'],
                          title: Text(option['label']),
                          enabled: !busy && !checked,
                        ),
                      ),
                  ],
                ),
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
                        feedback.last['correct'] ? 'Bonne réponse' : 'À revoir',
                      ),
                      subtitle: Text(feedback.last['explanation']),
                    ),
                  ),
                ),
                ListTile(
                  title: Text(feedback.last['source']['title']),
                  subtitle: Text(feedback.last['source']['version']),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () async {
                    try {
                      if (await launchUrl(
                        Uri.parse(feedback.last['source']['url']),
                        mode: LaunchMode.externalApplication,
                      )) {
                        return;
                      }
                    } catch (_) {}
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Impossible d’ouvrir cette source.'),
                        ),
                      );
                    }
                  },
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
                  onPressed: busy || selected == null ? null : _check,
                  child: Text(busy ? 'Vérification…' : 'Vérifier'),
                ),
            ],
            const SizedBox(height: 12),
            const AcademyGameLesson(
              title: 'Observer avant d’identifier',
              paragraphs: [
                "Compare la silhouette, les appendices, les marques et le milieu. Plusieurs indices sont plus utiles qu’une couleur isolée.",
                "En mode Habitats, tu retrouves le milieu cité dans la fiche. En mode Memory, tu associes les photos par paires.",
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => showMarinePhotoCredits(context),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Crédits photographiques'),
              ),
            ),
            Text(
              'Observe les organismes en gardant tes distances.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        );
}
