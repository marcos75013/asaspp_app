import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'academy_activity_header.dart';

import '../../../core/storage/auth_storage.dart';
import '../data/academy_game_api.dart';
import 'diving_sign_illustration.dart';

class DivingSignsPage extends StatefulWidget {
  const DivingSignsPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });

  final int clubId;
  final AcademyGameApi? api;
  final String? exerciseId;

  @override
  State<DivingSignsPage> createState() => _DivingSignsPageState();
}

class _DivingSignsPageState extends State<DivingSignsPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final links = <String, String>{};
  List<Json> rounds = [];
  List<Json> previews = [];
  Map<String, Uint8List> media = {};
  Json? result;
  int version = 0;
  int roundIndex = 0;
  String? selected;
  bool loading = true;
  bool failed = false;
  bool clubChanged = false;

  Json get round => rounds[roundIndex];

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
    final board = {
      ...value,
      'rounds':
          value['rounds'] ??
          [
            {
              'id': 'board',
              'title': 'Les essentiels',
              'left': value['left'],
              'right': value['right'],
            },
          ],
    };
    final available = exerciseItems(board, 'rounds', widget.exerciseId);
    final photos = {
      for (final entry in Map<String, String>.from(
        value['media'] ?? {},
      ).entries)
        entry.key: base64Decode(entry.value),
    };
    if (!mounted || clubChanged) return;
    setState(() {
      previews = List<Json>.from(value['previews'] ?? []);
      media = photos;
      rounds = available;
      version = value['contentVersion'];
    });
  });

  Future<void> _grade() => _request(() async {
    final value = await api.checkSigns(
      version,
      Map.of(links),
      roundId: round['id'],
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
      if (mounted && !clubChanged) setState(() => failed = true);
    } finally {
      if (mounted && !clubChanged) setState(() => loading = false);
    }
  }

  void _openRound(int index) => setState(() {
    roundIndex = index;
    result = null;
    links.clear();
    selected = null;
    failed = false;
  });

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
    final base = Theme.of(context);
    final dark = base.brightness == Brightness.dark;
    final water = Color(dark ? 0xFF0A1D2B : 0xFFEDF8FA);
    final theme = base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: Color(dark ? 0xFF61E3D0 : 0xFF006B60),
        onPrimary: Color(dark ? 0xFF062C2E : 0xFFFFFFFF),
        primaryContainer: Color(dark ? 0xFF164748 : 0xFFD4F5EE),
        surface: Color(dark ? 0xFF132D3F : 0xFFFFFFFF),
        onSurface: Color(dark ? 0xFFE9F7FA : 0xFF112E3A),
        onSurfaceVariant: Color(dark ? 0xFFA8C5CF : 0xFF42616B),
        outlineVariant: Color(dark ? 0xFF305365 : 0xFFB8D5DB),
        tertiary: Color(dark ? 0xFFFFCF78 : 0xFF7D4A06),
        tertiaryContainer: Color(dark ? 0xFF433626 : 0xFFFFEDD2),
      ),
    );
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: water,
        appBar: AcademyActivityHeader(
          title: 'Les signes de plongée',
          backgroundColor: water,
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1, -1.2),
              radius: 1.35,
              colors: [Color(dark ? 0xFF174953 : 0xFFD6F3EE), water],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: clubChanged
                    ? const Text(
                        'Le club actif a changé. Reviens à ton accueil.',
                      )
                    : rounds.isEmpty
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
                            _game(context, bounds.maxWidth, water),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _game(BuildContext context, double width, Color water) {
    final left = List<Json>.from(round['left']);
    final right = List<Json>.from(round['right']);
    final corrections = List<Json>.from(result?['pairs'] ?? []);
    final explanations = Map<String, String>.from(
      result?['explanations'] ?? {},
    );
    final descriptions = {for (final card in left) card['id']: card['label']};
    final rightLabels = {for (final card in right) card['id']: card['label']};
    final wrong = {
      for (final item in corrections)
        if (!item['correct']) item['leftId'],
    };
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 310);
    const padding = EdgeInsets.fromLTRB(16, 10, 16, 14);
    const connectorWidth = 34.0;
    final labelWidth = math.max(
      1.0,
      (width - padding.horizontal - connectorWidth) / 2 - 22,
    );
    final labelStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(
          height: 1.25,
          color: colors.onSurface,
          fontWeight: FontWeight.w600,
        );
    final figureSize = left.any((card) => media.containsKey(card['id']))
        ? math.min(100.0, labelWidth)
        : 49.0;
    var rowHeight = 94.0;
    final measure = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    for (final (cards, figureHeight) in [(left, figureSize), (right, 0.0)]) {
      for (final card in cards) {
        measure.text = TextSpan(text: card['label'], style: labelStyle);
        measure.layout(maxWidth: labelWidth);
        rowHeight = math.max(rowHeight, measure.height + figureHeight + 23);
      }
    }
    measure.dispose();
    final canAdvance = roundIndex + 1 < rounds.length;
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: ValueKey(round['id']),
            padding: padding,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.exerciseId == null ? 'DIVE ACADEMY' : 'RÉVISION',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    rounds.length == 1
                        ? 'TOUS NIVEAUX'
                        : 'SÉRIE ${roundIndex + 1} / ${rounds.length}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: links.length / left.length),
                  duration: motion,
                  builder: (_, progress, _) => LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    color: colors.primary,
                    backgroundColor: colors.outlineVariant,
                    semanticsLabel: 'Liens tracés',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(
                  'Relie les signes',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: colors.onSurface,
                    letterSpacing: -.7,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Touche un geste, puis sa signification. Touche à nouveau le geste pour modifier son lien.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              if (rounds.length > 1)
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    for (final (index, item) in rounds.indexed)
                      ChoiceChip(
                        label: Text(item['title']),
                        selected: index == roundIndex,
                        showCheckmark: false,
                        onSelected: loading
                            ? null
                            : (_) {
                                if (index != roundIndex) _openRound(index);
                              },
                      ),
                  ],
                )
              else
                Text(round['title'], style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  result == null
                      ? '${links.length} / ${left.length} liens tracés'
                      : "${result!['score']} / ${result!['total']} liens corrects",
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        for (final card in left)
                          _SignCard(
                            height: rowHeight,
                            label: card['label'],
                            labelStyle: labelStyle,
                            sign: card['id'],
                            figureSize: figureSize,
                            photo: media[card['id']],
                            active: selected == card['id'],
                            target: rightLabels[links[card['id']]],
                            linked: links.containsKey(card['id']),
                            wrong: wrong.contains(card['id']),
                            motion: motion,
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
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        for (final (index, card) in left.indexed)
                          if (links[card['id']] case final String target)
                            TweenAnimationBuilder<double>(
                              key: ValueKey((card['id'], target)),
                              tween: Tween(begin: 0, end: 1),
                              duration: motion,
                              curve: Curves.easeOutCubic,
                              builder: (_, progress, _) => CustomPaint(
                                painter: _Link(
                                  from: index,
                                  to: right.indexWhere(
                                    (item) => item['id'] == target,
                                  ),
                                  rowHeight: rowHeight,
                                  progress: progress,
                                  color: wrong.contains(card['id'])
                                      ? colors.tertiary
                                      : colors.primary,
                                  dashed: wrong.contains(card['id']),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        for (final card in right)
                          _SignCard(
                            height: rowHeight,
                            label: card['label'],
                            labelStyle: labelStyle,
                            linked: links.containsValue(card['id']),
                            motion: motion,
                            onTap: selected == null || loading || result != null
                                ? null
                                : () => _connect(card['id']),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (failed)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'La vérification a échoué. Tes liens sont conservés. Réessaie.',
                  ),
                ),
              if (result != null)
                for (final correction in corrections)
                  _Correction(
                    correct: correction['correct'],
                    gesture: descriptions[correction['leftId']],
                    meaning: rightLabels[correction['expectedRightId']],
                    explanation: explanations[correction['leftId']],
                  ),
              if (previews.isNotEmpty && widget.exerciseId == null)
                ExpansionTile(
                  title: const Text('Aperçus des gestes à filmer'),
                  subtitle: const Text('Hors score · Mouvement à valider'),
                  children: [
                    for (final preview in previews)
                      if (media[preview['id']] case final Uint8List photo)
                        ListTile(
                          leading: SizedBox(
                            width: 58,
                            child: _SignPhoto(photo: photo),
                          ),
                          title: Text(preview['label']),
                          subtitle: Text(preview['note']),
                          trailing: const Icon(Icons.zoom_in),
                          onTap: () => _zoom(context, preview['label'], photo),
                        ),
                  ],
                ),
            ],
          ),
        ),
        ColoredBox(
          color: water,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        loading ||
                            (result == null && links.length != left.length)
                        ? null
                        : result == null
                        ? _grade
                        : () => _openRound(
                            canAdvance ? roundIndex + 1 : roundIndex,
                          ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    child: Text(
                      loading
                          ? 'Vérification…'
                          : result == null
                          ? 'Vérifier les liens'
                          : canAdvance
                          ? 'Série suivante'
                          : 'Rejouer',
                    ),
                  ),
                ),
                if (result != null && canAdvance)
                  TextButton(
                    onPressed: () => _openRound(roundIndex),
                    child: const Text('Rejouer cette série'),
                  ),
                const SizedBox(height: 7),
                Text(
                  'Illustrations en brouillon · À revoir avec ton moniteur.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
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

class _SignCard extends StatelessWidget {
  const _SignCard({
    required this.height,
    required this.label,
    required this.labelStyle,
    required this.linked,
    required this.motion,
    this.sign,
    this.photo,
    this.figureSize = 49,
    this.active = false,
    this.target,
    this.wrong = false,
    this.onTap,
  });

  final double height;
  final String label;
  final TextStyle labelStyle;
  final bool linked;
  final Duration motion;
  final String? sign, target;
  final Uint8List? photo;
  final double figureSize;
  final bool active, wrong;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final emphasized = active || linked;
    final accent = wrong ? colors.tertiary : colors.primary;
    final radius = BorderRadius.circular(15);
    return Semantics(
      selected: sign == null ? null : active,
      label: target == null ? null : 'Relié à $target',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: AnimatedContainer(
          duration: motion,
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: wrong
                ? colors.tertiaryContainer
                : emphasized
                ? colors.primaryContainer
                : colors.surface,
            border: Border.all(
              color: emphasized ? accent : colors.outlineVariant,
              width: active ? 2 : 1,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: radius,
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (sign != null)
                          AnimatedScale(
                            scale: active ? 1.05 : 1,
                            duration: motion,
                            curve: Curves.easeOutCubic,
                            child: SizedBox.square(
                              dimension: figureSize,
                              child: photo == null
                                  ? CustomPaint(
                                      painter: DivingSignIllustration(
                                        sign!,
                                        accent,
                                      ),
                                    )
                                  : _SignPhoto(photo: photo!),
                            ),
                          ),
                        Text(
                          label,
                          style: labelStyle,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (photo != null)
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: IconButton(
                    tooltip: 'Agrandir le geste : $label',
                    onPressed: () => _zoom(context, label, photo!),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.surface,
                      foregroundColor: colors.onSurface,
                      minimumSize: const Size.square(36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    iconSize: 18,
                    icon: const Icon(Icons.zoom_in),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignPhoto extends StatelessWidget {
  const _SignPhoto({required this.photo});

  final Uint8List photo;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(9),
    child: Image.memory(
      photo,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    ),
  );
}

void _zoom(BuildContext context, String label, Uint8List photo) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(label),
      content: SizedBox(
        width: 400,
        child: AspectRatio(aspectRatio: 1, child: _SignPhoto(photo: photo)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    ),
  );
}

class _Correction extends StatelessWidget {
  const _Correction({
    required this.correct,
    required this.gesture,
    required this.meaning,
    this.explanation,
  });

  final bool correct;
  final String gesture, meaning;
  final String? explanation;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: correct ? colors.primaryContainer : colors.tertiaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          dense: true,
          leading: Icon(
            correct ? Icons.check_circle_outline : Icons.info_outline,
            semanticLabel: correct ? 'Correct' : 'À revoir',
            color: correct ? colors.primary : colors.tertiary,
          ),
          title: Text(
            meaning,
            style: TextStyle(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            explanation == null ? gesture : '$gesture · $explanation',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

class _Link extends CustomPainter {
  const _Link({
    required this.from,
    required this.to,
    required this.rowHeight,
    required this.progress,
    required this.color,
    required this.dashed,
  });

  final int from, to;
  final double rowHeight, progress;
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final start = rowHeight * (from + .5);
    final finish = rowHeight * (to + .5);
    final path = Path()
      ..moveTo(2, start)
      ..cubicTo(
        size.width * .6,
        start,
        size.width * .4,
        finish,
        size.width - 2,
        finish,
      );
    final metric = path.computeMetrics().first;
    final visible = metric.length * progress;
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (dashed) {
      for (double offset = 0; offset < visible; offset += 8) {
        canvas.drawPath(
          metric.extractPath(offset, math.min(visible, offset + 4)),
          stroke,
        );
      }
    } else {
      canvas.drawPath(metric.extractPath(0, visible), stroke);
    }
    final dot = Paint()..color = color;
    canvas.drawCircle(Offset(2, start), 2, dot);
    if (progress == 1) {
      canvas.drawCircle(Offset(size.width - 2, finish), 2, dot);
    }
  }

  @override
  bool shouldRepaint(_Link old) =>
      old.from != from ||
      old.to != to ||
      old.rowHeight != rowHeight ||
      old.progress != progress ||
      old.color != color ||
      old.dashed != dashed;
}
