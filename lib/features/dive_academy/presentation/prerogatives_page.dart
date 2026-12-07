import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_game_frame.dart';
import 'package:url_launcher/url_launcher.dart';

class PrerogativesPage extends StatefulWidget {
  const PrerogativesPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;

  @override
  State<PrerogativesPage> createState() => _PrerogativesPageState();
}

class _PrerogativesPageState extends State<PrerogativesPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  Json? catalogue;
  int round = 0;
  Json? get board => catalogue == null
      ? null
      : {...catalogue!, ...List<Json>.from(catalogue!['rounds'])[round]};
  Json? result;
  final links = <String, String>{};
  String? selected;
  bool loading = true;
  bool failed = false;
  bool clubChanged = false;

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
    final value = await api.exerciseBoard('qui-peut-plonger-ou');
    if (mounted && !clubChanged) {
      setState(
        () => catalogue = {
          ...value,
          'rounds': exerciseItems(value, 'rounds', widget.exerciseId),
        },
      );
    }
  });

  Future<void> _grade() => _request(() async {
    final value = await api.checkExercise(
      'qui-peut-plonger-ou',
      board!['contentVersion'],
      {'roundId': board!['id'], 'links': Map.of(links)},
    );
    if (mounted && !clubChanged) setState(() => result = value);
  });

  Future<void> _request(Future<void> Function() action) async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _connect(String right) {
    final left = selected;
    if (left == null) return;
    setState(() {
      links.removeWhere((key, target) => key != left && target == right);
      links[left] = right;
      selected = null;
      failed = false;
    });
  }

  @override
  Widget build(BuildContext context) => AcademyGameFrame(
    title: 'Qui peut plonger où ?',
    builder: (context) => clubChanged
        ? const Text('Le club actif a changé. Reviens à ton accueil.')
        : board == null
        ? (failed
              ? TextButton(
                  onPressed: _load,
                  child: const Text('Plateau indisponible · Réessayer'),
                )
              : const CircularProgressIndicator(
                  semanticsLabel: 'Chargement du tableau',
                ))
        : LayoutBuilder(
            builder: (context, bounds) =>
                _game(context, Theme.of(context), bounds.maxWidth),
          ),
  );

  void _selectRound(int index) => setState(() {
    round = index;
    links.clear();
    result = null;
    selected = null;
    failed = false;
  });

  Widget _game(BuildContext context, ThemeData theme, double width) {
    final left = List<Json>.from(board!['left']);
    final right = List<Json>.from(board!['right']);
    final corrections = List<Json>.from(result?['pairs'] ?? []);
    final rightLabels = {for (final card in right) card['id']: card['label']};
    final wrong = {
      for (final item in corrections)
        if (!item['correct']) item['leftId'],
    };
    final color = theme.colorScheme.primary;
    final rounds = List<Json>.from(catalogue!['rounds']);
    const connectorWidth = 42.0;
    final labelWidth = math.max(
      1.0,
      (width - PulseTheme.pagePadding.horizontal - connectorWidth) / 2 - 20,
    );
    final labelStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(
          inherit: false,
          height: 1.35,
          fontSize: 14,
          color: theme.colorScheme.onSurface,
        );
    var rowHeight = 99.0;
    final measure = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    for (final (cards, figureHeight) in [(left, 0.0), (right, 0.0)]) {
      for (final card in cards) {
        measure.text = TextSpan(text: card['label'], style: labelStyle);
        measure.layout(maxWidth: labelWidth);
        rowHeight = math.max(rowHeight, measure.height + figureHeight + 26);
      }
    }
    measure.dispose();
    return SingleChildScrollView(
      padding: PulseTheme.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AcademyGameIntro(
            title: 'Connais tes prérogatives',
            level: 'TOUS NIVEAUX',
            description:
                'Touche une carte à gauche, puis sa correspondance à droite. Tu peux modifier chaque lien avant de vérifier.',
          ),
          const SizedBox(height: 12),
          if (rounds.length > 3)
            DropdownButtonFormField<int>(
              key: ValueKey(round),
              initialValue: round,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Série ${round + 1} sur ${rounds.length}',
                filled: true,
                fillColor: theme.colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              items: [
                for (final (index, item) in rounds.indexed)
                  DropdownMenuItem(value: index, child: Text(item['title'])),
              ],
              onChanged: loading
                  ? null
                  : (index) {
                      if (index != null) _selectRound(index);
                    },
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (index, item) in rounds.indexed)
                  ChoiceChip(
                    label: Text(item['title']),
                    selected: round == index,
                    onSelected: loading ? null : (_) => _selectRound(index),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(board!['context']),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            result == null
                ? '${links.length} / ${left.length} liens tracés'
                : '${result!['score']} / ${result!['total']} liens corrects',
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    for (final card in left)
                      _card(
                        label: card['label'],
                        labelStyle: labelStyle,
                        height: rowHeight,
                        sign: card['id'],
                        color: color,
                        active: selected == card['id'],
                        target: rightLabels[links[card['id']]],
                        onTap: loading || result != null
                            ? null
                            : () => setState(() => selected = card['id']),
                      ),
                  ],
                ),
              ),
              SizedBox(
                width: connectorWidth,
                height: rowHeight * left.length,
                child: CustomPaint(
                  painter: _Links(
                    [
                      for (var index = 0; index < left.length; index++)
                        if (links.containsKey(left[index]['id']))
                          (
                            from: index,
                            to: right.indexWhere(
                              (card) => card['id'] == links[left[index]['id']],
                            ),
                            wrong: wrong.contains(left[index]['id']),
                          ),
                    ],
                    rowHeight,
                    color,
                    theme.colorScheme.error,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    for (final card in right)
                      _card(
                        label: card['label'],
                        labelStyle: labelStyle,
                        height: rowHeight,
                        color: color,
                        active: false,
                        onTap: selected == null || loading || result != null
                            ? null
                            : () => _connect(card['id']),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (failed)
            const Text(
              'La vérification a échoué. Tes liens sont conservés. Réessaie.',
            ),
          if (result != null)
            for (var index = 0; index < corrections.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  "${corrections[index]['correct'] ? 'Correct' : 'À revoir'} · ${left[index]['label']} → ${rightLabels[corrections[index]['expectedRightId']]}",
                ),
              ),
          if (result != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(result!['explanation']),
              ),
            ),
          FilledButton(
            onPressed:
                loading || (result == null && links.length != left.length)
                ? null
                : result == null
                ? _grade
                : () => setState(() {
                    result = null;
                    links.clear();
                  }),
            child: Text(
              loading
                  ? 'Vérification…'
                  : result == null
                  ? 'Vérifier les liens'
                  : 'Rejouer',
            ),
          ),
          const SizedBox(height: 12),
          const AcademyGameLesson(
            title: 'Distinguer aptitude et cadre de la sortie',
            paragraphs: [
              'PE indique une évolution encadrée et PA l’autonomie dans l’espace associé. Le numéro désigne la profondeur maximale de cet espace.',
              'Le directeur de plongée fixe les caractéristiques de la sortie. Une palanquée tient compte des conditions les plus restrictives applicables à ses membres et à ses mélanges.',
            ],
          ),
          const SizedBox(height: 12),
          Text("Sources consultées le ${board!['checkedOn']}"),
          for (final source in List<Json>.from(board!['sources']))
            ListTile(
              title: Text(source['title']),
              subtitle: Text(source['version']),
              trailing: const Icon(Icons.open_in_new),
              onTap: () async {
                final opened = await launchUrl(
                  Uri.parse(source['url']),
                  mode: LaunchMode.externalApplication,
                );
                if (!opened && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Impossible d’ouvrir cette source.'),
                    ),
                  );
                }
              },
            ),
          const SizedBox(height: 12),
          Text(
            'Recette pédagogique · Contenu à revoir avec un moniteur. Le cadre affiché concerne les situations de ce jeu.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _card({
    required String label,
    required TextStyle? labelStyle,
    required double height,
    required Color color,
    required bool active,
    String? sign,
    String? target,
    VoidCallback? onTap,
  }) {
    return Semantics(
      selected: sign == null ? null : active,
      label: target == null ? null : 'Relié à $target',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Card(
          margin: const EdgeInsets.all(4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: active
                  ? color
                  : Theme.of(context).colorScheme.outlineVariant,
              width: active ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label, style: labelStyle, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Links extends CustomPainter {
  const _Links(this.links, this.row, this.color, this.error);
  final List<({int from, int to, bool wrong})> links;
  final double row;
  final Color color;
  final Color error;

  @override
  void paint(Canvas canvas, Size size) {
    for (final link in links) {
      final from = row * (link.from + .5);
      final to = row * (link.to + .5);
      final path = Path()
        ..moveTo(0, from)
        ..cubicTo(size.width * .55, from, size.width * .45, to, size.width, to);
      canvas.drawPath(
        path,
        Paint()
          ..color = link.wrong ? error : color
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_Links oldDelegate) =>
      oldDelegate.links != links ||
      oldDelegate.row != row ||
      oldDelegate.color != color ||
      oldDelegate.error != error;
}
