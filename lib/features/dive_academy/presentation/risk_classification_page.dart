import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_game_frame.dart';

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
  int roundIndex = 0;
  List<Json> get rounds => (board?['rounds'] as List?)?.cast<Json>() ?? [];
  Json get round => rounds.isEmpty ? board! : rounds[roundIndex];
  bool busy = true;
  bool failed = false;
  bool clubChanged = false;

  bool get locked => busy || clubChanged || result != null;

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
    if (mounted && !clubChanged) setState(() => board = value);
  });

  Future<void> _verify() => _request(() async {
    final version = board!['contentVersion'] as int;
    final value = rounds.isEmpty
        ? await api.checkRisks(
            version,
            Map.of(classification),
            Map.of(decisions),
          )
        : await api.checkExercise('risques-de-plongee', version, {
            'scenarioId': round['id'],
            'classification': Map.of(classification),
            'decisions': Map.of(decisions),
          });
    if (mounted && !clubChanged) setState(() => result = value);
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
        round['cards'],
      ).firstWhere((card) => card['id'] == id);
      announcement = "${card['label']} classé dans $label";
      failed = false;
    });
  }

  void _openRound(int index) {
    scrollController.jumpTo(0);
    setState(() {
      roundIndex = index;
      failed = false;
      classification.clear();
      decisions.clear();
      result = null;
      selected = null;
      announcement = null;
    });
  }

  @override
  Widget build(BuildContext context) => AcademyGameFrame(
    title: 'Classe les risques',
    builder: (context) => clubChanged
        ? const Text('Le club actif a changé. Reviens à ton accueil.')
        : board != null
        ? _game(Theme.of(context))
        : failed
        ? TextButton(
            onPressed: _load,
            child: const Text('Jeu indisponible · Réessayer'),
          )
        : const CircularProgressIndicator(
            semanticsLabel: 'Chargement des cartes',
          ),
  );

  Widget _game(ThemeData theme) {
    final cards = List<Json>.from(round['cards']);
    final categories = List<Json>.from(board!['categories']);
    final scenarios = List<Json>.from(round['situations']);
    final actions = List<Json>.from(board!['actions']);
    final labels = {
      for (final item in [...cards, ...categories, ...scenarios, ...actions])
        item['id']: item['label'] ?? item['title'],
    };
    final graded = result;
    final colors = theme.colorScheme;
    return SingleChildScrollView(
      controller: scrollController,
      padding: PulseTheme.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AcademyGameIntro(
            title: 'Identifie les risques',
            level: 'TOUS NIVEAUX',
            description:
                'Glisse une carte vers sa famille, ou sélectionne-la puis choisis une famille. Tu peux modifier tes choix.',
          ),
          if (rounds.length > 1) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey(roundIndex),
              initialValue: roundIndex,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Situation ${roundIndex + 1} sur ${rounds.length}',
                filled: true,
                fillColor: colors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              items: [
                for (final (index, entry) in rounds.indexed)
                  DropdownMenuItem(value: index, child: Text(entry['title'])),
              ],
              onChanged: busy
                  ? null
                  : (index) {
                      if (index != null) _openRound(index);
                    },
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [for (final card in cards) _card(card, labels)],
          ),
          const SizedBox(height: 12),
          Text('Familles de risques', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, bounds) {
              final tileWidth = (bounds.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in categories)
                    SizedBox(
                      width: tileWidth,
                      child: _category(category, theme),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: classification.length / cards.length,
              minHeight: 6,
              semanticsLabel: 'Cartes classées',
            ),
          ),
          const SizedBox(height: 6),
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
                                    () => decisions[scenario['id']] =
                                        action['id'],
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
            Text(
              'Décisions de la palanquée',
              style: theme.textTheme.titleMedium,
            ),
            for (final item in List<Json>.from(graded['decisions']))
              _review(item, labels),
            const SizedBox(height: 10),
            if (roundIndex + 1 < rounds.length)
              FilledButton(
                onPressed: () => _openRound(roundIndex + 1),
                child: const Text('Situation suivante'),
              ),
            OutlinedButton(
              onPressed: () => _openRound(roundIndex),
              child: const Text('Rejouer'),
            ),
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
          const AcademyGameLesson(
            title: 'Comment distinguer les familles ?',
            paragraphs: [
              'Cherche d’abord ce que la carte décrit. L’état d’un équipier relève des facteurs humains, le défaut d’un équipement du matériel et les conditions du site de l’environnement.',
              'La coordination, les rôles et les messages relèvent de l’organisation. Le trajet, ses limites et le repli font partie de la planification.',
              'Plusieurs facteurs peuvent se cumuler. Ici, chaque carte vise le facteur qu’elle décrit le plus directement.',
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Situations fictives · Exercice en cours de validation pédagogique.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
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
    final count = classification.values.where((value) => value == id).length;
    final icon = switch (id) {
      'humain' => Icons.people_outline,
      'materiel' => Icons.build_outlined,
      'milieu' => Icons.water,
      'organisation' => Icons.groups_outlined,
      _ => Icons.route_outlined,
    };
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          !locked &&
          List<Json>.from(
            round['cards'],
          ).any((card) => card['id'] == details.data),
      onAcceptWithDetails: (details) => _classify(details.data, id, label),
      builder: (context, candidates, _) => AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: candidates.isEmpty
              ? theme.colorScheme.surface
              : theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: OutlinedButton(
          onPressed: locked || selected == null
              ? null
              : () {
                  final card = selected!;
                  _classify(card, id, label);
                  cardFocus[card]?.requestFocus();
                },
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(72),
            padding: const EdgeInsets.all(8),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(height: 4),
              Text(label, textAlign: TextAlign.center),
              if (count > 0)
                Text(
                  '$count classée${count > 1 ? 's' : ''}',
                  style: theme.textTheme.labelSmall,
                ),
            ],
          ),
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
