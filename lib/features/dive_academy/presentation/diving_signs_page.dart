import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'academy_activity_header.dart';

import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'diving_sign_illustration.dart';

class DivingSignsPage extends StatefulWidget {
  const DivingSignsPage({super.key, required this.clubId, this.api});
  final int clubId;
  final AcademyGameApi? api;

  @override
  State<DivingSignsPage> createState() => _DivingSignsPageState();
}

class _DivingSignsPageState extends State<DivingSignsPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  Json? board;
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
    final value = await api.signsBoard();
    if (mounted) setState(() => board = value);
  });

  Future<void> _grade() => _request(() async {
    final value = await api.checkSigns(board!['contentVersion'], Map.of(links));
    if (mounted) setState(() => result = value);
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
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: const AcademyActivityHeader(title: 'Les signes de plongée'),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: clubChanged
                  ? const Center(
                      child: Text(
                        'Le club actif a changé. Reviens à ton accueil.',
                      ),
                    )
                  : board == null
                  ? Center(
                      child: failed
                          ? TextButton(
                              onPressed: _load,
                              child: const Text(
                                'Plateau indisponible · Réessayer',
                              ),
                            )
                          : const CircularProgressIndicator(
                              semanticsLabel: 'Chargement des signes',
                            ),
                    )
                  : LayoutBuilder(
                      builder: (context, bounds) =>
                          _game(context, theme, bounds.maxWidth),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _game(BuildContext context, ThemeData theme, double width) {
    final left = List<Json>.from(board!['left']);
    final right = List<Json>.from(board!['right']);
    final corrections = List<Json>.from(result?['pairs'] ?? []);
    final rightLabels = {for (final card in right) card['id']: card['label']};
    final wrong = {
      for (final item in corrections)
        if (!item['correct']) item['leftId'],
    };
    final accents = PulseAccent.teal.colors(theme.brightness);
    final color = accents.foreground;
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
    for (final (cards, figureHeight) in [(left, 42.0), (right, 0.0)]) {
      for (final card in cards) {
        measure.text = TextSpan(text: card['label'], style: labelStyle);
        measure.layout(maxWidth: labelWidth);
        rowHeight = math.max(rowHeight, measure.height + figureHeight + 26);
      }
    }
    measure.dispose();
    return ListView(
      padding: PulseTheme.pagePadding,
      children: [
        Text(
          'DÉMO LOCALE · TOUS NIVEAUX',
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        const Text(
          'Relie les signes',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Touche un geste, puis sa signification. Pour modifier un lien, sélectionne à nouveau le geste.',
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
        FilledButton(
          onPressed: loading || (result == null && links.length != left.length)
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
        Text(
          'Gestes illustrés en brouillon · À revoir avec ton moniteur avant la plongée.',
          style: theme.textTheme.bodySmall,
        ),
      ],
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
                  if (sign != null)
                    CustomPaint(
                      size: const Size.square(42),
                      painter: DivingSignIllustration(sign, color),
                    ),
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
