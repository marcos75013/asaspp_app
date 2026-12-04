import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

class RiskClassificationPage extends StatefulWidget {
  const RiskClassificationPage({super.key, required this.clubId, this.api});
  final int clubId;
  final AcademyGameApi? api;

  @override
  State<RiskClassificationPage> createState() => _RiskClassificationPageState();
}

class _RiskClassificationPageState extends State<RiskClassificationPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scrollController = ScrollController();
  final classification = <String, String>{};
  final decisions = <String, String>{};
  final cardFocus = <String, FocusNode>{};
  String? selected;
  String? announcement;
  Json? board;
  Json? result;
  bool busy = true;
  bool failed = false;
  bool clubChanged = false;

  bool get locked => busy || result != null;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_clubChanged);
    _load();
  }

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_clubChanged);
    for (final node in cardFocus.values) {
      node.dispose();
    }
    scrollController.dispose();
    super.dispose();
  }

  void _clubChanged() => setState(() => clubChanged = true);

  Future<void> _load() => _request(() async {
    final value = await api.riskBoard();
    if (mounted) setState(() => board = value);
  });

  Future<void> _verify() => _request(() async {
    final value = await api.checkRisks(
      board!['contentVersion'],
      Map.of(classification),
      Map.of(decisions),
    );
    if (mounted) setState(() => result = value);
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

  void _classify(String id, String categoryId, String label) {
    if (locked) return;
    setState(() {
      classification[id] = categoryId;
      selected = null;
      final card = List<Json>.from(
        board!['cards'],
      ).firstWhere((card) => card['id'] == id);
      announcement = "${card['label']} classé dans $label";
      failed = false;
    });
  }

  void _replay() {
    scrollController.jumpTo(0);
    setState(() {
      classification.clear();
      decisions.clear();
      result = null;
      selected = null;
      announcement = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Classe les risques')),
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
                      child: const Text('Jeu indisponible · Réessayer'),
                    )
                  : const CircularProgressIndicator(
                      semanticsLabel: 'Chargement des cartes',
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _game(ThemeData theme) {
    final cards = List<Json>.from(board!['cards']);
    final categories = List<Json>.from(board!['categories']);
    final scenarios = List<Json>.from(board!['situations']);
    final actions = List<Json>.from(board!['actions']);
    final labels = {
      for (final item in [...cards, ...categories, ...scenarios, ...actions])
        item['id']: item['label'] ?? item['title'],
    };
    final graded = result;
    final accent = PulseAccent.teal.colors(theme.brightness);
    return ListView(
      controller: scrollController,
      padding: PulseTheme.pagePadding,
      children: [
        Text(
          'DÉMO LOCALE · TOUS NIVEAUX',
          style: TextStyle(
            color: accent.foreground,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Identifie les risques',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Glisse une carte vers sa famille, ou sélectionne-la puis choisis une famille. Tu peux modifier tes choix.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [for (final card in cards) _card(card, labels)],
        ),
        const SizedBox(height: 12),
        Text('Familles de risques', style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          children: [
            for (final category in categories) _category(category, theme),
          ],
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            "${classification.length} / ${cards.length} cartes classées"
            "${announcement == null ? '' : ' · $announcement'}",
          ),
        ),
        const SizedBox(height: 22),
        Text('Que décide la palanquée ?', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final scenario in scenarios)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(scenario['title'], style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(scenario['context']),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final action in actions)
                        ChoiceChip(
                          label: Text(action['label']),
                          selected: decisions[scenario['id']] == action['id'],
                          onSelected: locked
                              ? null
                              : (_) => setState(
                                  () =>
                                      decisions[scenario['id']] = action['id'],
                                ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (graded != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            header: true,
            child: Text(
              "${graded['score']} / ${graded['total']} cartes bien classées",
              style: theme.textTheme.titleLarge,
            ),
          ),
          for (final item in List<Json>.from(graded['classifications']))
            _review(item, labels),
          Text('Décisions de la palanquée', style: theme.textTheme.titleMedium),
          for (final item in List<Json>.from(graded['decisions']))
            _review(item, labels),
          OutlinedButton(onPressed: _replay, child: const Text('Rejouer')),
        ] else ...[
          if (failed)
            const Text(
              'La vérification a échoué. Tes choix sont conservés. Réessaie.',
            ),
          FilledButton(
            onPressed:
                busy ||
                    classification.length != cards.length ||
                    decisions.length != scenarios.length
                ? null
                : _verify,
            child: Text(busy ? 'Correction en cours…' : 'Vérifier le tri'),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'Situations fictives · Exercice en cours de validation pédagogique.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _card(Json card, Map<dynamic, dynamic> labels) {
    final id = card['id'] as String;
    final label = card['label'] as String;
    final category = labels[classification[id]];
    return LongPressDraggable<String>(
      data: id,
      maxSimultaneousDrags: locked ? 0 : 1,
      feedback: Material(
        color: Colors.transparent,
        child: Chip(label: Text(label)),
      ),
      child: ChoiceChip(
        focusNode: cardFocus.putIfAbsent(id, FocusNode.new),
        label: Text(category == null ? label : '$label · $category'),
        selected: selected == id,
        onSelected: locked
            ? null
            : (active) => setState(() {
                selected = active ? id : null;
                announcement = active ? '$label sélectionné' : null;
              }),
      ),
    );
  }

  Widget _category(Json category, ThemeData theme) {
    final id = category['id'] as String;
    final label = category['label'] as String;
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => !locked,
      onAcceptWithDetails: (details) => _classify(details.data, id, label),
      builder: (_, candidates, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: candidates.isEmpty
              ? theme.colorScheme.surfaceContainer
              : theme.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: OutlinedButton(
          onPressed: locked || selected == null
              ? null
              : () {
                  final card = selected!;
                  _classify(card, id, label);
                  cardFocus[card]?.requestFocus();
                },
          child: Text(label),
        ),
      ),
    );
  }

  Widget _review(Json item, Map<dynamic, dynamic> labels) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      item['correct'] ? Icons.check_circle_outline : Icons.info_outline,
    ),
    title: Text(
      "${item['correct'] ? 'Correct' : 'À revoir'} · ${labels[item['id']]}",
    ),
    subtitle: Text("${labels[item['expected']]} · ${item['explanation']}"),
  );
}
