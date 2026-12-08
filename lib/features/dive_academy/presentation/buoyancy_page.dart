import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_game_frame.dart';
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
  final scroll = ScrollController();
  final seen = <String>{};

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
    scroll.dispose();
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
        if (result['status'] == 'COMPLETE') {
          seen.add(scenarios[selected]['id'] as String);
        }
        pendingAction = null;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AcademyGameFrame(
    title: 'Maîtrise ton gilet',
    builder: (context) => changedClub
        ? const Text('Le club actif a changé. Reviens à ton accueil.')
        : board != null
        ? _simulation(Theme.of(context))
        : failed
        ? TextButton(
            onPressed: _load,
            child: const Text('Simulation indisponible · Réessayer'),
          )
        : const CircularProgressIndicator(
            semanticsLabel: 'Chargement de la simulation',
          ),
  );

  Widget _simulation(ThemeData theme) {
    final current = state!;
    final complete = current['status'] == 'COMPLETE';
    final reducedMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    final colors = theme.colorScheme;
    final trend = current['trend'] as String;
    final amount = _number(current['volume'] as num);
    final depth = _number(current['depth'] as num);
    final stable = current['stableObservations'] as int;
    return ListView(
      controller: scroll,
      padding: PulseTheme.pagePadding,
      children: [
        const AcademyGameIntro(
          title: 'Trouve l’équilibre',
          description:
              'Observe le plongeur puis ajuste son gilet virtuel. Trois observations stables valident la situation.',
        ),
        if (scenarios.length > 1) ...[
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            key: ValueKey(selected),
            initialValue: selected,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Situation ${selected + 1} sur ${scenarios.length}',
              filled: true,
              fillColor: colors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            items: [
              for (final (index, scenario) in scenarios.indexed)
                DropdownMenuItem(value: index, child: Text(scenario['title'])),
            ],
            onChanged: busy
                ? null
                : (index) {
                    if (index != null) setState(() => _reset(index));
                  },
          ),
          const SizedBox(height: 8),
          Text('${seen.length} / ${scenarios.length} équilibres trouvés'),
        ],
        const SizedBox(height: 12),
        Text(scenarios[selected]['context']),
        const SizedBox(height: 14),
        BuoyancyScene(
          depth: (current['depth'] as num).toDouble(),
          volume: (current['volume'] as num).toDouble(),
          reducedMotion: reducedMotion,
          trend: trend,
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _reading(
                  theme,
                  'Tendance',
                  trend,
                  'Profondeur · $depth m',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _reading(
                  theme,
                  'Volume du gilet',
                  amount,
                  'Unités fictives',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: stable / 3,
            minHeight: 6,
            semanticsLabel: 'Observations stables',
          ),
        ),
        const SizedBox(height: 6),
        Text('$stable / 3 observations stables'),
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
        if ((current['message'] as String).isNotEmpty) ...[
          const SizedBox(height: 12),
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
        ],
        if (finished && selected + 1 < scenarios.length) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () {
              setState(() => _reset(selected + 1));
              scroll.jumpTo(0);
            },
            child: const Text('Situation suivante'),
          ),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: busy ? null : () => setState(() => _reset(selected)),
          icon: const Icon(Icons.replay),
          label: const Text('Recommencer cette situation'),
        ),
        const SizedBox(height: 12),
        const AcademyGameLesson(
          title: 'Comprendre les réactions du gilet',
          paragraphs: [
            'Le volume du gilet change avec l’air qu’il contient. À quantité d’air égale, une pression ambiante plus faible laisse le gaz se dilater, et une pression plus forte le comprime.',
            'Dans le jeu, Gonfler et Purger modifient la quantité d’air. Observer avance d’une étape sans la modifier. Le mouvement peut se prolonger après une commande.',
            'Les unités, les déplacements et le nombre d’observations appartiennent au modèle fictif.',
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Modèle fictif simplifié. Les unités et mouvements sont illustratifs. En plongée, l’apprentissage du gilet se fait avec un moniteur. Contenu pédagogique en cours de validation.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  String _number(num value) => value.toStringAsFixed(1).replaceAll('.', ',');

  Widget _reading(ThemeData theme, String label, String value, String detail) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(detail),
            ],
          ),
        ),
      );
}
