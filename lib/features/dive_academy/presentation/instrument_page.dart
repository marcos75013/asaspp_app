import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

enum InstrumentGame {
  dtr('mission-dtr', 'Mission DTR', 'Lis la chronologie de remontée'),
  computer(
    'ordinateur-virtuel',
    'Mon ordinateur',
    'Explore les zones de l’instrument',
  );

  const InstrumentGame(this.id, this.title, this.subtitle);
  final String id, title, subtitle;
}

class InstrumentPage extends StatefulWidget {
  const InstrumentPage({
    super.key,
    required this.game,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final InstrumentGame game;
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;
  @override
  State<InstrumentPage> createState() => _InstrumentPageState();
}

class _InstrumentPageState extends State<InstrumentPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scroll = ScrollController();
  List<Json> rounds = [];
  int version = 0, index = 0, score = 0;
  bool busy = true, failed = false, switched = false;
  String? selected;
  Json? feedback;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_switchClub);
    _load();
  }

  void _switchClub() => setState(() => switched = true);

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_switchClub);
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final board = await api.exerciseBoard(widget.game.id);
      rounds = exerciseItems(board, 'rounds', widget.exerciseId);
      if (rounds.isEmpty) throw const FormatException('Exercice vide');
      version = board['contentVersion'];
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _check() async {
    if (busy || selected == null || feedback != null || switched) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await api.checkExercise(widget.game.id, version, {
        'roundId': rounds[index]['id'],
        'choice': selected,
      });
      feedback = result;
      if (result['correct'] == true) score++;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _advance() {
    scroll.jumpTo(0);
    setState(() {
      if (index == rounds.length) {
        index = 0;
        score = 0;
      } else {
        index++;
      }
      selected = null;
      feedback = null;
      failed = false;
    });
  }

  void _select(String id) => setState(() {
    selected = id;
    failed = false;
  });

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: Text(widget.game.title)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: switched
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : rounds.isEmpty
                  ? (busy
                        ? const CircularProgressIndicator()
                        : TextButton(
                            onPressed: _load,
                            child: const Text(
                              'Chargement impossible · Réessayer',
                            ),
                          ))
                  : ListView(
                      controller: scroll,
                      padding: PulseTheme.pagePadding,
                      children: [
                        const Text('EXERCICE FICTIF · N2–N3'),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value:
                              (index + (feedback == null ? 0 : 1)) /
                              rounds.length,
                        ),
                        const SizedBox(height: 16),
                        if (index == rounds.length) ...[
                          Text(
                            'Ton bilan',
                            style: theme.textTheme.headlineMedium,
                          ),
                          Text('$score / ${rounds.length} réponses justes'),
                          FilledButton(
                            onPressed: _advance,
                            child: const Text('Rejouer'),
                          ),
                        ] else
                          ..._round(theme),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _round(ThemeData theme) {
    final round = rounds[index];
    final tiles = List<Json>.from(round['tiles']);
    final locked = busy || feedback != null;
    return [
      Text('Question ${index + 1} sur ${rounds.length}'),
      const SizedBox(height: 8),
      Semantics(
        header: true,
        child: Text(round['prompt'], style: theme.textTheme.titleLarge),
      ),
      const SizedBox(height: 14),
      if (widget.game == InstrumentGame.computer)
        _Display(
          tiles: tiles,
          selected: selected,
          onSelect: locked ? null : _select,
        )
      else ...[
        Card(
          child: Column(
            children: [
              for (final (i, tile) in tiles.indexed)
                ListTile(
                  leading: CircleAvatar(child: Text('${i + 1}')),
                  title: Text(tile['label']),
                  subtitle: Text(tile['value']),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        RadioGroup<String>(
          groupValue: selected,
          onChanged: (id) {
            if (id != null && !locked) _select(id);
          },
          child: Column(
            children: [
              for (final option in List<Json>.from(round['options']))
                RadioListTile<String>(
                  value: option['id'],
                  enabled: !locked,
                  title: Text(option['label']),
                ),
            ],
          ),
        ),
      ],
      if (failed)
        const Text('Vérification indisponible. Réessaie avec ta sélection.'),
      if (feedback != null) ...[
        Semantics(
          liveRegion: true,
          child: Card(
            child: ListTile(
              title: Text(feedback!['correct'] ? 'Bonne réponse' : 'À revoir'),
              subtitle: Text(feedback!['explanation']),
            ),
          ),
        ),
        FilledButton(
          onPressed: _advance,
          child: Text(
            index + 1 == rounds.length ? 'Voir mon bilan' : 'Continuer',
          ),
        ),
      ] else
        FilledButton(
          onPressed: locked || selected == null ? null : _check,
          child: Text(busy ? 'Vérification…' : 'Vérifier'),
        ),
      const SizedBox(height: 12),
      Text(
        widget.game == InstrumentGame.dtr
            ? 'Durées imposées par le scénario. Usage pédagogique uniquement.'
            : 'Écran simulé pour apprendre à lire les indications.',
        style: theme.textTheme.bodySmall,
      ),
    ];
  }
}

class _Display extends StatelessWidget {
  const _Display({
    required this.tiles,
    required this.selected,
    required this.onSelect,
  });
  final List<Json> tiles;
  final String? selected;
  final ValueChanged<String>? onSelect;
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff183c34);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xff15242e),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xff63818c), width: 3),
      ),
      child: LayoutBuilder(
        builder: (_, constraints) => Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final tile in tiles)
              SizedBox(
                width: (constraints.maxWidth - 4) / 2,
                child: Semantics(
                  selected: selected == tile['id'],
                  child: Material(
                    color: selected == tile['id']
                        ? const Color(0xff85e3ca)
                        : const Color(0xffc7dad0),
                    borderRadius: BorderRadius.circular(8),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onSelect == null
                          ? null
                          : () => onSelect!(tile['id']),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tile['label'],
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              tile['value'],
                              style: const TextStyle(
                                color: ink,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (selected == tile['id'])
                              const Icon(Icons.check, size: 16, color: ink),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
