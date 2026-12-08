import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_game_frame.dart';
import 'equipment_diagram.dart';

enum EquipmentGame {
  inspection(
    'controle-materiel',
    'Check ton matériel',
    'Repère les anomalies · Tous niveaux',
    Icons.fact_check_outlined,
  ),
  assembly(
    'montage-materiel',
    'Monte ton équipement',
    'Place les pièces dans le bon ordre · N1–N2',
    Icons.extension_outlined,
  );

  const EquipmentGame(this.id, this.title, this.subtitle, this.icon);
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
}

class EquipmentPage extends StatefulWidget {
  const EquipmentPage({
    super.key,
    required this.clubId,
    required this.game,
    this.api,
  });
  final int clubId;
  final EquipmentGame game;
  final AcademyGameApi? api;

  @override
  State<EquipmentPage> createState() => _EquipmentPageState();
}

class _EquipmentPageState extends State<EquipmentPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  Json? board;
  Json? result;
  bool busy = true;
  bool failed = false;
  bool clubChanged = false;
  int round = 0;
  int caseIndex = 0;

  List<Json> get scenarios => List<Json>.from(board?['scenarios'] ?? []);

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
    final value = await api.equipmentBoard(widget.game.id);
    if (mounted) setState(() => board = value);
  });

  Future<void> _submit(Json answers) => _request(() async {
    final value = await api
        .checkEquipment(widget.game.id, board!['contentVersion'], {
          ...answers,
          if (scenarios.isNotEmpty) 'scenarioId': scenarios[caseIndex]['id'],
        });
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

  @override
  Widget build(BuildContext context) =>
      AcademyGameFrame(title: widget.game.title, builder: _content);

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    if (clubChanged) {
      return const Text('Le club actif a changé. Reviens à ton accueil.');
    }
    if (board == null) {
      return failed
          ? Center(
              child: TextButton(
                onPressed: _load,
                child: const Text('Jeu indisponible · Réessayer'),
              ),
            )
          : const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Chargement du jeu',
              ),
            );
    }
    final inspection = widget.game == EquipmentGame.inspection;
    final cases = scenarios;
    final scenario = cases.isEmpty ? null : cases[caseIndex];
    final activeBoard = <String, dynamic>{
      ...board!,
      if (scenario != null) ...scenario,
    };
    return SingleChildScrollView(
      padding: PulseTheme.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AcademyGameIntro(
            title: scenario?['title'] ?? widget.game.title,
            level: inspection ? 'TOUS NIVEAUX' : 'N1–N2',
            description: scenario?['context'] ?? widget.game.subtitle,
          ),
          const SizedBox(height: 16),
          if (cases.length > 1) ...[
            DropdownButtonFormField<int>(
              initialValue: caseIndex,
              decoration: const InputDecoration(labelText: 'Situation'),
              isExpanded: true,
              items: [
                for (final (index, item) in cases.indexed)
                  DropdownMenuItem(
                    value: index,
                    child: Text(
                      '${index + 1} · ${item['title']}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (index) {
                      if (index == null || index == caseIndex) return;
                      setState(() {
                        caseIndex = index;
                        result = null;
                        failed = false;
                        round++;
                      });
                    },
            ),
            const SizedBox(height: 16),
          ],
          if (inspection)
            _Inspection(
              key: ValueKey(round),
              board: activeBoard,
              result: result,
              locked: busy || result != null,
              submit: _submit,
            )
          else
            _Assembly(
              key: ValueKey(round),
              board: activeBoard,
              result: result,
              locked: busy || result != null,
              submit: _submit,
            ),
          if (busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              semanticsLabel: 'Correction en cours',
            ),
          ],
          if (failed) ...[
            const SizedBox(height: 12),
            const Text(
              'La vérification a échoué. Tes choix sont conservés. Réessaie.',
            ),
          ],
          if (result != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => setState(() {
                result = null;
                round++;
              }),
              child: const Text('Rejouer'),
            ),
          ],
          const SizedBox(height: 16),
          AcademyGameLesson(
            title: inspection
                ? 'Lire une fiche de contrôle'
                : 'Comprendre le puzzle',
            paragraphs: inspection
                ? const [
                    'Compare l’observation au contrôle attendu sur la fiche. Une vérification manquante doit être signalée.',
                    'Consulte chaque correction pour savoir quel indice a déterminé la décision.',
                  ]
                : const [
                    'Associe les pièces à leurs repères puis suis les contraintes du scénario.',
                    'Le bilan distingue les emplacements et l’ordre du puzzle. Les règles du banc sont fictives.',
                  ],
          ),
          const SizedBox(height: 12),
          Text(
            'Matériel fictif · Entraînement à revoir avec ton moniteur.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Inspection extends StatefulWidget {
  const _Inspection({
    super.key,
    required this.board,
    required this.result,
    required this.locked,
    required this.submit,
  });
  final Json board;
  final Json? result;
  final bool locked;
  final ValueChanged<Json> submit;

  @override
  State<_Inspection> createState() => _InspectionState();
}

class _InspectionState extends State<_Inspection> {
  final decisions = <String, bool>{};
  String? selected;

  @override
  Widget build(BuildContext context) {
    final zones = List<Json>.from(widget.board['zones']);
    final labels = {for (final zone in zones) zone['id']: zone['label']};
    final ids = labels.keys.cast<String>().toList();
    final selectedZone = selected == null
        ? null
        : zones.firstWhere((zone) => zone['id'] == selected);
    final graded = widget.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _GameHeading(
          'Repère les anomalies',
          'Ouvre chaque zone du schéma et décide si l’observation mérite d’être signalée.',
        ),
        EquipmentDiagram(
          ids: ids,
          marker: (id) => _MapPoint(
            label: labels[id],
            icon: decisions.containsKey(id)
                ? Icons.check_rounded
                : Icons.search_rounded,
            selected: selected == id,
            activate: graded != null
                ? null
                : () => setState(() => selected = id),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final id in ids)
              ChoiceChip(
                label: Text(labels[id]),
                selected: selected == id,
                avatar: decisions.containsKey(id)
                    ? const Icon(Icons.check_rounded, size: 15)
                    : null,
                onSelected: graded != null
                    ? null
                    : (_) => setState(() => selected = id),
              ),
          ],
        ),
        if (selectedZone != null && graded == null)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selectedZone['label'],
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 5),
                  Text(selectedZone['observation']),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (flag, label) in [
                        (true, 'Signaler une anomalie'),
                        (false, 'Rien à signaler'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: decisions[selected] == flag,
                          onSelected: widget.locked
                              ? null
                              : (_) =>
                                    setState(() => decisions[selected!] = flag),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (graded != null) ...[
          const SizedBox(height: 12),
          _GameHeading(
            "${graded['score']} / ${graded['total']} décisions correctes",
            graded['debrief'],
          ),
          for (final review in List<Json>.from(graded['reviews']))
            _ReviewLine(
              title: labels[review['id']],
              text:
                  "${review['anomaly'] ? 'Anomalie à signaler' : 'Rien à signaler'} · ${review['explanation']}",
              correct: review['correct'],
            ),
        ] else ...[
          const SizedBox(height: 10),
          Text('${decisions.length} / ${ids.length} zones contrôlées'),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: widget.locked || decisions.length != ids.length
                ? null
                : () => widget.submit({'decisions': Map.of(decisions)}),
            child: const Text('Valider l’inspection'),
          ),
        ],
      ],
    );
  }
}

class _Assembly extends StatefulWidget {
  const _Assembly({
    super.key,
    required this.board,
    required this.result,
    required this.locked,
    required this.submit,
  });
  final Json board;
  final Json? result;
  final bool locked;
  final ValueChanged<Json> submit;

  @override
  State<_Assembly> createState() => _AssemblyState();
}

class _AssemblyState extends State<_Assembly> {
  final placements = <String, String>{};
  String? selected;

  void _place(String piece, String slot) => setState(() {
    if (placements[piece] != slot) {
      placements.removeWhere((key, target) => key == piece || target == slot);
      placements[piece] = slot;
    }
    selected = null;
  });

  @override
  Widget build(BuildContext context) {
    final pieces = {
      for (final piece in List<Json>.from(widget.board['pieces']))
        piece['id'] as String: piece['label'] as String,
    };
    final slots = {
      for (final slot in List<Json>.from(widget.board['slots']))
        slot['id'] as String: slot['label'] as String,
    };
    final bySlot = {
      for (final entry in placements.entries) entry.value: entry.key,
    };
    final graded = widget.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _GameHeading(
          'À toi de monter !',
          'Choisis une pièce puis son emplacement, ou fais-la glisser. L’ordre de placement compte.',
        ),
        EquipmentDiagram(
          ids: slots.keys.toList(),
          marker: (slot) => DragTarget<String>(
            onWillAcceptWithDetails: (_) => !widget.locked,
            onAcceptWithDetails: (details) => _place(details.data, slot),
            builder: (_, candidates, _) => _MapPoint(
              label: slots[slot]!,
              icon: bySlot.containsKey(slot) ? Icons.check_rounded : Icons.add,
              selected: candidates.isNotEmpty,
              activate: widget.locked || selected == null
                  ? null
                  : () => _place(selected!, slot),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final piece in pieces.entries)
              LongPressDraggable<String>(
                data: piece.key,
                maxSimultaneousDrags: widget.locked ? 0 : 1,
                feedback: Material(
                  color: Colors.transparent,
                  child: Chip(label: Text(piece.value)),
                ),
                child: ChoiceChip(
                  label: Text(piece.value),
                  selected: selected == piece.key,
                  avatar: placements.containsKey(piece.key)
                      ? const Icon(Icons.check, size: 15)
                      : null,
                  onSelected: widget.locked
                      ? null
                      : (active) => setState(
                          () => selected = active ? piece.key : null,
                        ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (final slot in slots.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                minimumSize: const Size.fromHeight(44),
              ),
              onPressed: widget.locked || selected == null
                  ? null
                  : () => _place(selected!, slot.key),
              child: Text(
                "${slot.value} · ${pieces[bySlot[slot.key]] ?? 'vide'}",
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text('${placements.length} / ${pieces.length} pièces placées'),
        if (placements.isNotEmpty)
          Text(
            'Ordre de pose · ${placements.keys.map((id) => pieces[id]).join(' → ')}',
          ),
        if (graded == null) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: widget.locked || placements.isEmpty
                ? null
                : () => setState(() {
                    placements.remove(placements.keys.last);
                    selected = null;
                  }),
            child: const Text('Retirer la dernière pièce'),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: widget.locked || placements.length != pieces.length
                ? null
                : () => widget.submit({
                    'placements': [
                      for (final entry in placements.entries)
                        {'pieceId': entry.key, 'slotId': entry.value},
                    ],
                  }),
            child: const Text('Vérifier le montage'),
          ),
        ] else ...[
          const SizedBox(height: 12),
          Text(
            "${graded['positions']['score']} / ${pieces.length} pièces bien placées · "
            "${graded['sequence']['satisfied']} / ${graded['sequence']['total']} repères d’ordre respectés",
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final pair in List<Json>.from(graded['positions']['pairs']))
            _ReviewLine(
              title: pieces[pair['leftId']]!,
              text: slots[pair['expectedRightId']]!,
              correct: pair['correct'],
            ),
          for (final rule in List<Json>.from(graded['sequence']['toReview']))
            _ReviewLine(
              title: 'Ordre de pose',
              text: rule['explanation'],
              correct: false,
            ),
        ],
      ],
    );
  }
}

class _MapPoint extends StatelessWidget {
  const _MapPoint({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activate,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? activate;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: activate,
    style: IconButton.styleFrom(
      foregroundColor: selected
          ? const Color(0xff102636)
          : const Color(0xffb0fbeb),
      backgroundColor: selected
          ? const Color(0xff67e8d2)
          : const Color(0xff102e40),
      disabledBackgroundColor: const Color(0xff102e40),
      disabledForegroundColor: const Color(0xffb0fbeb),
      side: const BorderSide(color: Color(0xff67e8d2)),
    ),
    icon: Icon(icon, size: 21),
  );
}

class _GameHeading extends StatelessWidget {
  const _GameHeading(this.title, this.description);
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(description),
      ],
    ),
  );
}

class _ReviewLine extends StatelessWidget {
  const _ReviewLine({
    required this.title,
    required this.text,
    required this.correct,
  });
  final String title;
  final String text;
  final bool correct;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(correct ? Icons.check_circle_outline : Icons.info_outline),
    title: Text("${correct ? 'Correct' : 'À revoir'} · $title"),
    subtitle: Text(text),
  );
}
