import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'buoyancy_scene.dart';

class BuoyancyPage extends StatefulWidget {
  const BuoyancyPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;

  @override
  State<BuoyancyPage> createState() => _BuoyancyPageState();
}

class _BuoyancyPageState extends State<BuoyancyPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  Json? board;
  Json? state;
  int selected = 0;
  bool busy = true;
  bool failed = false;
  bool changedClub = false;
  String? pendingAction;
  final actions = <String>[];

  List<Json> get scenarios => List<Json>.from(board!['scenarios']);
  bool get finished => state?['status'] != 'RUNNING';
  bool get locked => busy || changedClub || finished;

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
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final value = await api.exerciseBoard('maitrise-ton-gilet');
      if (!mounted || changedClub) return;
      if ((value['scenarios'] as List).isEmpty) {
        throw const FormatException('Simulation vide');
      }
      board = {
        ...value,
        'scenarios': exerciseItems(value, 'scenarios', widget.exerciseId),
      };
      _reset(0);
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _reset(int index) {
    selected = index;
    state = Map<String, dynamic>.from(scenarios[index]['initial']);
    actions.clear();
    failed = false;
    pendingAction = null;
  }

  Future<void> _act(String action) async {
    if (locked) return;
    final nextActions = [...actions, action];
    setState(() {
      busy = true;
      failed = false;
      pendingAction = action;
    });
    try {
      final result = await api.checkExercise(
        'maitrise-ton-gilet',
        board!['contentVersion'],
        {'scenarioId': scenarios[selected]['id'], 'actions': nextActions},
      );
      if (!mounted || changedClub) return;
      setState(() {
        actions.add(action);
        state = result;
        pendingAction = null;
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
        appBar: AppBar(title: const Text('Maîtrise ton gilet')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: changedClub
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : board == null
                  ? (failed
                        ? TextButton(
                            onPressed: _load,
                            child: const Text(
                              'Simulation indisponible · Réessayer',
                            ),
                          )
                        : const CircularProgressIndicator(
                            semanticsLabel: 'Chargement de la simulation',
                          ))
                  : _simulation(theme),
            ),
          ),
        ),
      ),
    );
  }

  Widget _simulation(ThemeData theme) {
    final current = state!;
    final complete = current['status'] == 'COMPLETE';
    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return ListView(
      padding: PulseTheme.pagePadding,
      children: [
        const Text('DÉMO LOCALE · N1–N2'),
        const SizedBox(height: 8),
        Text(
          'Trouve l’équilibre',
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Chaque commande avance d’une observation. Ajuste le gilet, puis observe trois étapes stables.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final (index, scenario) in scenarios.indexed)
              ChoiceChip(
                label: Text(scenario['title']),
                selected: selected == index,
                onSelected: busy ? null : (_) => setState(() => _reset(index)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(scenarios[selected]['context']),
        const SizedBox(height: 14),
        BuoyancyScene(
          depth: (current['depth'] as num).toDouble(),
          volume: (current['volume'] as num).toDouble(),
          reducedMotion: reducedMotion,
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            "${current['trend']} · ${(current['depth'] as num).toStringAsFixed(1).replaceAll('.', ',')} m",
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "Volume illustratif ${(current['volume'] as num).toStringAsFixed(1).replaceAll('.', ',')} unités",
        ),
        Text("${current['stableObservations']} / 3 observations stables"),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: locked ? null : () => _act('inflate'),
              icon: const Icon(Icons.add),
              label: const Text('Gonfler'),
            ),
            OutlinedButton.icon(
              onPressed: locked ? null : () => _act('vent'),
              icon: const Icon(Icons.remove),
              label: const Text('Purger'),
            ),
            FilledButton.icon(
              onPressed: locked ? null : () => _act('observe'),
              icon: const Icon(Icons.visibility_outlined),
              label: Text(busy ? 'Observation…' : 'Observer'),
            ),
          ],
        ),
        if (failed) ...[
          const Text(
            'La commande n’a pas pu être confirmée. Ta simulation est conservée.',
          ),
          TextButton(
            onPressed: busy || pendingAction == null
                ? null
                : () => _act(pendingAction!),
            child: const Text('Réessayer la commande'),
          ),
        ],
        if ((current['message'] as String).isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (finished)
                      Text(
                        complete ? 'Équilibre trouvé' : 'Observe cet écart',
                        style: theme.textTheme.titleLarge,
                      ),
                    Text(current['message']),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: busy ? null : () => setState(() => _reset(selected)),
          icon: const Icon(Icons.replay),
          label: const Text('Recommencer cette situation'),
        ),
        const SizedBox(height: 14),
        Text(
          'Modèle fictif simplifié. Les unités et mouvements sont illustratifs. En plongée, l’apprentissage du gilet se fait avec un moniteur. Contenu pédagogique en cours de validation.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
