import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_game_frame.dart';

class RifapPage extends StatefulWidget {
  const RifapPage({super.key, required this.clubId, this.api, this.exerciseId});
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;
  @override
  State<RifapPage> createState() => _RifapPageState();
}

class _RifapPageState extends State<RifapPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scroll = ScrollController();
  List<Json> questions = [];
  final feedback = <Json>[];
  int version = 0;
  int index = 0;
  final selected = <String>{};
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
      final board = await api.exerciseBoard('mission-rifap');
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
    if (busy || checked || selected.isEmpty || changedClub) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await api.checkExercise('mission-rifap', version, {
        'questionId': questions[index]['id'],
        'choices': selected.toList(),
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
      selected.clear();
      failed = false;
    });
  }

  @override
  Widget build(BuildContext context) => AcademyGameFrame(
    title: "Mission RIFAP",
    builder: (context) => _content(Theme.of(context)),
  );

  Widget _content(ThemeData theme) => changedClub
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
            const AcademyGameIntro(
              title: 'Organise le secours',
              level: 'N2–N4',
              description:
                  'À bord de l’Aster, participe à une simulation sur table. Plusieurs réponses sont attendues à chaque étape.',
            ),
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
              Card(
                child: ListTile(
                  leading: const Icon(Icons.medical_services_outlined),
                  title: Text(questions[index]['speaker']),
                  subtitle: Text(questions[index]['dialogue']),
                ),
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
              const SizedBox(height: 8),
              for (final option in List<Json>.from(questions[index]['options']))
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: selected.contains(option['id'])
                      ? theme.colorScheme.primaryContainer
                      : null,
                  child: CheckboxListTile(
                    title: Text(option['label']),
                    value: selected.contains(option['id']),
                    onChanged: busy || checked
                        ? null
                        : (value) => setState(() {
                            if (value == true) {
                              selected.add(option['id'] as String);
                            } else {
                              selected.remove(option['id']);
                            }
                          }),
                  ),
                ),
              Text('${selected.length} choix sélectionnés'),
              const SizedBox(height: 10),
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
                  onPressed: busy || selected.isEmpty ? null : _check,
                  child: Text(busy ? 'Vérification…' : 'Vérifier'),
                ),
            ],
            const SizedBox(height: 12),
            const AcademyGameLesson(
              title: 'Relire le message et le relais',
              paragraphs: [
                "Dans ces scènes fictives, identifie le lieu, les personnes concernées et les faits observés. Distingue une information confirmée d’une donnée encore inconnue.",
                "Le relais conserve les observations, les heures disponibles et les renseignements sur la plongée. Ces scénarios restent des exercices à faire valider en formation RIFAP.",
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Exercice fictif non certifiant. Revue par un formateur RIFAP en attente.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        );
}
