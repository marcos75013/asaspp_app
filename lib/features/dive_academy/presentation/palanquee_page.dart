import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

class PalanqueePage extends StatefulWidget {
  const PalanqueePage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;

  @override
  State<PalanqueePage> createState() => _PalanqueePageState();
}

class _PalanqueePageState extends State<PalanqueePage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final selected = <String>{};
  Json? attempt;
  bool busy = true;
  bool failed = false;
  bool feedback = false;
  bool clubChanged = false;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_changed);
    _load(_resume);
  }

  void _changed() => setState(() => clubChanged = true);

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_changed);
    super.dispose();
  }

  Future<Json> _resume() async {
    if (widget.exerciseId == null) return api.resume();
    final board = await api.exerciseBoard('ma-palanquee');
    return {
      'next': exerciseItems(board, 'questions', widget.exerciseId).single,
      'total': 1,
      'answered': 0,
      'contentVersion': board['contentVersion'],
    };
  }

  Future<Json> _answer(Json state, String step) async {
    if (widget.exerciseId == null) {
      return api.answer(state['id'], step, selected);
    }
    final result = await api.checkExercise(
      'ma-palanquee',
      state['contentVersion'],
      {'stepId': step, 'choices': selected.toList()},
    );
    return {
      'total': 1,
      'answered': 1,
      'score': result['correct'] == true ? 1 : 0,
      'feedback': result,
    };
  }

  Future<void> _load(Future<Json> Function() action) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await action();
      if (!mounted) return;
      setState(() {
        attempt = result;
        feedback = result['feedback'] != null;
        selected.clear();
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Ma palanquée')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: clubChanged
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : busy
                  ? const Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Chargement du jeu',
                      ),
                    )
                  : failed
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('La tentative est indisponible.'),
                          TextButton(
                            onPressed: () => _load(_resume),
                            child: const Text('Recharger la tentative'),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: PulseTheme.pagePadding,
                      children: _content(theme),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(ThemeData theme) {
    final state = attempt!;
    final step = state['next'] as Json?;
    final report = state['feedback'] as Json?;
    final done = step == null;
    final answered = state['answered'] as int;
    final total = state['total'] as int;
    return [
      Text('DÉMO LOCALE  ·  N2–N4', style: theme.textTheme.labelLarge),
      const SizedBox(height: 12),
      LinearProgressIndicator(
        value: answered / total,
        semanticsLabel: 'Progression',
      ),
      const SizedBox(height: 16),
      if (feedback && report != null) ...[
        Text('Retour sur ta réponse', style: theme.textTheme.headlineSmall),
        for (final reply in report['replies'])
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(reply),
            ),
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            report['correct']
                ? Icons.check_circle_outline
                : Icons.lightbulb_outline,
          ),
          title: Text(report['correct'] ? 'Bien vu !' : 'À retenir'),
          subtitle: Text(report['explanation']),
        ),
        FilledButton(
          onPressed: () => setState(() => feedback = false),
          child: Text(done ? 'Voir mon bilan' : 'Continuer'),
        ),
      ] else if (done) ...[
        const Icon(Icons.groups_rounded, size: 56),
        Text('Débrief de la palanquée', style: theme.textTheme.headlineSmall),
        Text("${state['score']} / $total réponses justes"),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => _load(
            () => widget.exerciseId == null
                ? api.restart(state['id'])
                : _resume(),
          ),
          child: const Text('Rejouer'),
        ),
      ] else ...[
        Text(
          'Échange ${answered + 1} sur $total',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        Text(
          answered == 0 ? 'Fais connaissance' : 'Poursuis le dialogue',
          style: const TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xff102f43), Color(0xff195457)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xff62e1ce),
                  foregroundColor: const Color(0xff0b1e2d),
                  child: Text((step['speaker'] as String).substring(0, 1)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step['speaker'],
                        style: const TextStyle(
                          color: Color(0xff8ff1df),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step['dialogue'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(step['prompt'], style: theme.textTheme.titleMedium),
        if (step['type'] == 'MULTIPLE')
          const Text('Plusieurs choix possibles.'),
        const SizedBox(height: 8),
        for (final option in step['options'])
          Card(
            child: ListTile(
              selected: selected.contains(option['id']),
              leading: Icon(
                selected.contains(option['id'])
                    ? Icons.check_circle
                    : Icons.circle_outlined,
              ),
              title: Text(option['label']),
              onTap: () => setState(() {
                if (step['type'] != 'MULTIPLE') selected.clear();
                if (!selected.add(option['id'])) selected.remove(option['id']);
              }),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: selected.isEmpty
              ? null
              : () => _load(() => _answer(state, step['id'])),
          child: Text(
            answered == 0 && step['type'] == 'MULTIPLE'
                ? 'Poser les questions'
                : 'Valider ma réponse',
          ),
        ),
      ],
      const SizedBox(height: 16),
      Text(
        'Équipiers fictifs · Exercice en cours de validation pédagogique.',
        style: theme.textTheme.bodySmall,
      ),
    ];
  }
}
