import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

class BriefingPage extends StatefulWidget {
  const BriefingPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;

  @override
  State<BriefingPage> createState() => _BriefingPageState();
}

class _BriefingPageState extends State<BriefingPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  Json? board;
  Json? result;
  int variant = 0;
  bool busy = true;
  bool failed = false;
  bool clubChanged = false;
  final cards = <Json>[];

  List<Json> get scenarios => List<Json>.from(board!['scenarios']);
  Json get scenario => scenarios[variant];

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_clubChanged);
    _load();
  }

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_clubChanged);
    super.dispose();
  }

  void _clubChanged() => setState(() => clubChanged = true);

  Future<void> _load() => _request(() async {
    final loaded = await api.briefingBoard();
    if (!mounted) return;
    board = {
      ...loaded,
      'scenarios': exerciseItems(loaded, 'scenarios', widget.exerciseId),
    };
    _select(0);
  });

  Future<void> _verify() => _request(() async {
    final graded = await api.checkBriefing(
      board!['contentVersion'],
      scenario['id'],
      cards.map((card) => card['id'] as String).toList(),
    );
    if (mounted) setState(() => result = graded);
  });

  Future<void> _request(Future<void> Function() action) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _select(int index) => setState(() {
    variant = index;
    cards
      ..clear()
      ..addAll(List<Json>.from(scenario['cards']));
    result = null;
    failed = false;
  });

  void _move(int from, int to) => setState(() {
    cards.insert(to, cards.removeAt(from));
    result = null;
    failed = false;
  });

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Organise ton briefing')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: clubChanged
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : board != null
                  ? _game(theme)
                  : failed
                  ? TextButton(
                      onPressed: _load,
                      child: const Text('Briefing indisponible · Réessayer'),
                    )
                  : const CircularProgressIndicator(
                      semanticsLabel: 'Chargement du briefing',
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _game(ThemeData theme) {
    final colors = PulseAccent.teal.colors(theme.brightness);
    final graded = result;
    return ReorderableListView(
      padding: PulseTheme.pagePadding,
      buildDefaultDragHandles: false,
      onReorder: (from, to) {
        if (!busy) _move(from, to > from ? to - 1 : to);
      },
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DÉMO LOCALE · N2–N4',
            style: TextStyle(
              color: colors.foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Construis ton briefing',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (var index = 0; index < scenarios.length; index++)
                ChoiceChip(
                  label: Text(scenarios[index]['title']),
                  selected: variant == index,
                  onSelected: busy
                      ? null
                      : (selected) {
                          if (selected) _select(index);
                        },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            color: colors.background,
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(scenario['context']),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Maintiens la poignée pour déplacer une carte, ou utilise les flèches. Plusieurs ordres peuvent convenir.',
          ),
          const SizedBox(height: 12),
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          if (failed)
            const Text(
              'La vérification a échoué. Ton classement est conservé.',
            ),
          if (graded != null) ...[
            Card(
              color: colors.background,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      graded['satisfied'] == graded['total']
                          ? 'Ton briefing tient la route'
                          : '${graded['satisfied']} / ${graded['total']} repères respectés',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: colors.foreground,
                      ),
                    ),
                    for (final item in List<Json>.from(graded['toReview']))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(item['explanation']),
                      ),
                  ],
                ),
              ),
            ),
          ],
          FilledButton(
            onPressed: busy ? null : _verify,
            child: Text(
              busy
                  ? 'Vérification…'
                  : failed
                  ? 'Réessayer'
                  : 'Valider le briefing',
            ),
          ),
          if (graded != null)
            OutlinedButton(
              onPressed: () => _select(variant),
              child: const Text('Rejouer'),
            ),
          const SizedBox(height: 12),
          Text(
            'Scénario fictif · Exercice en cours de validation pédagogique.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      children: [
        for (var i = 0; i < cards.length; i++)
          Card(
            key: ValueKey(cards[i]['id']),
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
              child: Row(
                children: [
                  Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: colors.foreground,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(cards[i]['label'])),
                  IconButton(
                    tooltip: "Monter ${cards[i]['label']}",
                    onPressed: busy || i == 0 ? null : () => _move(i, i - 1),
                    icon: const Icon(Icons.keyboard_arrow_up),
                  ),
                  IconButton(
                    tooltip: "Descendre ${cards[i]['label']}",
                    onPressed: busy || i == cards.length - 1
                        ? null
                        : () => _move(i, i + 1),
                    icon: const Icon(Icons.keyboard_arrow_down),
                  ),
                  ReorderableDelayedDragStartListener(
                    enabled: !busy,
                    index: i,
                    child: const Listener(
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 36,
                        height: 48,
                        child: Icon(Icons.drag_indicator),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
