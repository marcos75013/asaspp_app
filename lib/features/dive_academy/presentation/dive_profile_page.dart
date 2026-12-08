import 'package:flutter/material.dart';
import 'academy_activity_header.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

class DiveProfilePage extends StatefulWidget {
  const DiveProfilePage({super.key, required this.clubId, this.api});
  final int clubId;
  final AcademyGameApi? api;
  @override
  State<DiveProfilePage> createState() => _DiveProfilePageState();
}

class _DiveProfilePageState extends State<DiveProfilePage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  Json? result;
  List<Json> scenarios = [];
  int scenarioIndex = 0;
  Json? get board => scenarios.isEmpty ? null : scenarios[scenarioIndex];
  final drafts = <int, Map<String, Json>>{};
  bool showExample = false;
  final feedbackHeading = GlobalKey();
  final graphAnchor = GlobalKey();
  final scroll = ScrollController();
  final positions = <String, Json>{};
  bool busy = true, failed = false, switched = false;
  int selected = 0;
  Offset? dragPosition;
  bool get locked => busy || switched || result != null;
  List<Json> get points => List<Json>.from(board!['points']);
  List<int> get depths => List<int>.from(board!['depths']);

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

  void _reset() {
    drafts.remove(scenarioIndex);
    _openScenario(scenarioIndex);
  }

  void _openScenario(int index) {
    scenarioIndex = index;
    positions.clear();
    for (final point in points) {
      positions[point['id']] = Map<String, dynamic>.from(point['initial']);
    }
    positions.addAll(drafts[index] ?? {});
    selected = 0;
    showExample = false;
    result = null;
    failed = false;
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final data = await api.exerciseBoard('profil-de-plongee');
      if (!mounted || switched) return;
      if ((data['points'] as List).isEmpty) {
        throw const FormatException('Profil vide');
      }
      final cases = data['scenarios'] as List?;
      scenarios = cases == null || cases.isEmpty
          ? [data]
          : [
              for (final entry in cases.cast<Json>())
                {
                  ...entry,
                  'contentVersion': data['contentVersion'],
                  'title': data['title'],
                },
            ];
      _openScenario(0);
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _check() async {
    if (locked) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final feedback = await api.checkExercise(
        'profil-de-plongee',
        board!['contentVersion'],
        {
          if (board!['scenarioId'] != null) 'scenarioId': board!['scenarioId'],
          'positions': Map<String, Json>.of(positions),
        },
      );
      if (mounted && !switched) {
        result = feedback;
        _reveal(feedbackHeading);
      }
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _reveal(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final anchor = key.currentContext;
      if (!mounted || anchor == null) return;
      Scrollable.ensureVisible(
        anchor,
        alignment: .12,
        duration: MediaQuery.disableAnimationsOf(anchor)
            ? Duration.zero
            : const Duration(milliseconds: 260),
      );
    });
  }

  void _move(int index, int time, int depth) {
    if (locked) return;
    final point = points[index];
    setState(() {
      selected = index;
      positions[point['id']] = {
        'time': time.clamp(point['minTime'] as int, point['maxTime'] as int),
        'depth': depth,
      };
      drafts[scenarioIndex] = Map<String, Json>.of(positions);
      failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final base = PulseTheme.build(Theme.of(context).brightness);
    final dark = base.brightness == Brightness.dark;
    final water = Color(dark ? 0xFF0A1D2B : 0xFFEAF7F8);
    final accent = Color(dark ? 0xFF63E4D2 : 0xFF00695F);
    final theme = base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        onPrimary: Color(dark ? 0xFF062E30 : 0xFFFFFFFF),
        surface: Color(dark ? 0xFF132D3F : 0xFFFFFFFF),
        outlineVariant: Color(dark ? 0xFF365966 : 0xFFBEDADD),
        secondaryContainer: Color(dark ? 0xFF184655 : 0xFFCEEAE7),
        onSecondaryContainer: Color(dark ? 0xFFE0FFFA : 0xFF113E3F),
      ),
    );
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: water,
        appBar: AcademyActivityHeader(
          title: 'Profil de plongée',
          backgroundColor: water,
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1, -1.2),
              radius: 1.4,
              colors: [Color(dark ? 0xFF174653 : 0xFFD8F4EF), water],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: switched
                    ? const Text(
                        'Le club actif a changé. Reviens à ton accueil.',
                      )
                    : board == null
                    ? (failed
                          ? TextButton(
                              onPressed: _load,
                              child: const Text(
                                'Chargement impossible · Réessayer',
                              ),
                            )
                          : const CircularProgressIndicator())
                    : SingleChildScrollView(
                        controller: scroll,
                        padding: PulseTheme.pagePadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'DIVE ACADEMY · N2–N3',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              board!['title'] ?? 'Construis le profil',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (scenarios.length > 1) ...[
                              const SizedBox(height: 14),
                              DropdownButtonFormField<int>(
                                key: ValueKey(scenarioIndex),
                                initialValue: scenarioIndex,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText:
                                      'Scénario ${scenarioIndex + 1} sur ${scenarios.length}',
                                  filled: true,
                                  fillColor: theme.colorScheme.surface,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                items: [
                                  for (final (index, scenario)
                                      in scenarios.indexed)
                                    DropdownMenuItem(
                                      value: index,
                                      child: Text(scenario['name']),
                                    ),
                                ],
                                onChanged: busy
                                    ? null
                                    : (index) {
                                        if (index != null) {
                                          setState(() => _openScenario(index));
                                        }
                                      },
                              ),
                            ],
                            const SizedBox(height: 14),
                            const Text(
                              'Touche un point pour le sélectionner. Maintiens-le pour le déplacer, ou utilise les commandes.',
                            ),
                            const SizedBox(height: 12),
                            _panel(
                              theme,
                              ExpansionTile(
                                key: ValueKey(('constraints', scenarioIndex)),
                                initiallyExpanded: true,
                                leading: Icon(
                                  Icons.flag_outlined,
                                  color: accent,
                                ),
                                title: const Text('Contraintes du scénario'),
                                childrenPadding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  12,
                                ),
                                children: [
                                  for (final instruction in List<String>.from(
                                    board!['instructions'],
                                  ))
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 5),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text('• $instruction'),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            KeyedSubtree(
                              key: graphAnchor,
                              child: _graph(theme),
                            ),
                            if (showExample)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'Trait plein · ton tracé   /   Tirets · exemple corrigé',
                                ),
                              ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                for (final (i, point) in points.indexed)
                                  ChoiceChip(
                                    label: Text(point['label']),
                                    selected: selected == i,
                                    onSelected: locked
                                        ? null
                                        : (_) => setState(() => selected = i),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (result == null)
                              _panel(
                                theme,
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: _controls(),
                                  ),
                                ),
                              ),

                            if (failed)
                              const Text(
                                'Vérification indisponible. Tes points sont conservés. Réessaie.',
                              ),
                            const SizedBox(height: 12),
                            if (result == null)
                              FilledButton(
                                onPressed: locked ? null : _check,
                                child: Text(
                                  busy ? 'Vérification…' : 'Vérifier le profil',
                                ),
                              )
                            else ...[
                              _feedback(theme),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: () => setState(() {
                                  result = null;
                                  showExample = false;
                                  failed = false;
                                }),
                                child: const Text('Ajuster mes points'),
                              ),
                              if (scenarioIndex + 1 < scenarios.length)
                                OutlinedButton(
                                  onPressed: () {
                                    setState(
                                      () => _openScenario(scenarioIndex + 1),
                                    );
                                    scroll.jumpTo(0);
                                  },
                                  child: const Text('Scénario suivant'),
                                ),
                              TextButton(
                                onPressed: () => setState(_reset),
                                child: const Text('Recommencer'),
                              ),
                            ],
                            const SizedBox(height: 12),
                            _panel(
                              theme,
                              const ExpansionTile(
                                leading: Icon(Icons.lightbulb_outline),
                                title: Text('Comment lire le profil ?'),
                                childrenPadding: EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  14,
                                ),
                                children: [
                                  Text(
                                    'L’axe horizontal donne le temps écoulé et l’axe vertical la profondeur. À droite, le temps avance. Vers le bas, la profondeur augmente.',
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Un segment horizontal garde la même profondeur. Sa durée est l’écart entre ses deux points. Compare ensuite ton tracé à un exemple qui respecte les contraintes.',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Exercice schématique. Durées et palier imposés pour ce scénario. Contenu en attente de validation pédagogique.',
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(ThemeData theme, Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: theme.colorScheme.surface,
      border: Border.all(color: theme.colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );

  Widget _feedback(ThemeData theme) {
    final score = result!['score'];
    final total = result!['total'];
    final checks = List<Json>.from(result!['checks']);
    return _panel(
      theme,
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Semantics(
                key: feedbackHeading,
                liveRegion: true,
                header: true,
                child: Text(
                  '$score / $total contraintes respectées',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            for (final check in checks)
              ListTile(
                leading: Icon(
                  check['correct']
                      ? Icons.check_circle_outline
                      : Icons.info_outline,
                  color: check['correct']
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                  semanticLabel: check['correct'] ? 'Respectée' : 'À corriger',
                ),
                title: Text(check['label']),
                subtitle: Text(check['explanation']),
              ),
            if (result!['example'] != null)
              SwitchListTile(
                title: const Text('Superposer un exemple corrigé'),
                value: showExample,
                onChanged: (value) {
                  setState(() => showExample = value);
                  if (value) _reveal(graphAnchor);
                },
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _controls() {
    final point = points[selected];
    final position = positions[point['id']]!;
    return [
      Semantics(
        liveRegion: true,
        child: Text(
          '${point['label']} · ${position['time']} min · ${position['depth']} m',
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Diminuer le temps',
            onPressed: locked || position['time'] <= point['minTime']
                ? null
                : () =>
                      _move(selected, position['time'] - 1, position['depth']),
            icon: const Icon(Icons.remove),
          ),
          Text("${position['time']} min"),
          IconButton(
            tooltip: 'Augmenter le temps',
            onPressed: locked || position['time'] >= point['maxTime']
                ? null
                : () =>
                      _move(selected, position['time'] + 1, position['depth']),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      const Text('Temps en minutes'),
      Slider(
        value: (position['time'] as int).toDouble(),
        min: (point['minTime'] as int).toDouble(),
        max: (point['maxTime'] as int).toDouble(),
        divisions: point['maxTime'] - point['minTime'],
        label: "${position['time']} min",
        semanticFormatterCallback: (value) => '${value.round()} minutes',
        onChanged: locked
            ? null
            : (value) => _move(selected, value.round(), position['depth']),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Diminuer la profondeur',
            onPressed: locked || position['depth'] == depths.first
                ? null
                : () => _move(
                    selected,
                    position['time'],
                    depths[depths.indexOf(position['depth']) - 1],
                  ),
            icon: const Icon(Icons.remove),
          ),
          Text("${position['depth']} m"),
          IconButton(
            tooltip: 'Augmenter la profondeur',
            onPressed: locked || position['depth'] == depths.last
                ? null
                : () => _move(
                    selected,
                    position['time'],
                    depths[depths.indexOf(position['depth']) + 1],
                  ),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      const Text('Profondeur en mètres'),
      Slider(
        value: depths.indexOf(position['depth']).toDouble(),
        min: 0,
        max: (depths.length - 1).toDouble(),
        divisions: depths.length - 1,
        label: "${position['depth']} m",
        semanticFormatterCallback: (value) => '${depths[value.round()]} mètres',
        onChanged: locked
            ? null
            : (value) =>
                  _move(selected, position['time'], depths[value.round()]),
      ),
    ];
  }

  Widget _graph(ThemeData theme) {
    final dark = theme.brightness == Brightness.dark;
    final color = theme.colorScheme.primary;
    final end = board!['endTime'] as int;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF164456), Color(0xFF102A3D)]
              : const [Color(0xFFD3F0EF), Color(0xFFF0FAFB)],
        ),
      ),
      child: SizedBox(
        height: 250,
        child: LayoutBuilder(
          builder: (_, constraints) {
            final plot = Rect.fromLTWH(43, 26, constraints.maxWidth - 62, 184);
            Offset location(int time, int depth) => Offset(
              plot.left + time / end * plot.width,
              plot.top + depth / depths.last * plot.height,
            );
            return Stack(
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: showExample ? 1 : 0),
                    duration: reducedMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 360),
                    builder: (_, progress, _) => CustomPaint(
                      painter: _ProfilePainter(
                        exampleProgress: progress,
                        positions: [
                          location(0, 0),
                          for (final point in points)
                            location(
                              positions[point['id']]!['time'],
                              positions[point['id']]!['depth'],
                            ),
                          location(end, 0),
                        ],
                        plot: plot,
                        color: color,
                        depths: depths,
                        selection: selected,
                        example: showExample
                            ? [
                                location(0, 0),
                                for (final point in points)
                                  location(
                                    result!['example'][point['id']]['time'],
                                    result!['example'][point['id']]['depth'],
                                  ),
                                location(end, 0),
                              ]
                            : null,
                        exampleColor: dark
                            ? const Color(0xFFFFCB79)
                            : const Color(0xFF80490A),
                        end: end,
                        textColor: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                for (final (i, point) in points.indexed)
                  Positioned(
                    left:
                        location(
                          positions[point['id']]!['time'],
                          positions[point['id']]!['depth'],
                        ).dx -
                        22,
                    top:
                        location(
                          positions[point['id']]!['time'],
                          positions[point['id']]!['depth'],
                        ).dy -
                        22,
                    child: Semantics(
                      button: true,
                      label: 'Point ${point['label']}',
                      selected: selected == i,
                      child: GestureDetector(
                        onLongPressStart: locked
                            ? null
                            : (_) {
                                dragPosition = location(
                                  positions[point['id']]!['time'],
                                  positions[point['id']]!['depth'],
                                );
                              },
                        onLongPressCancel: () => dragPosition = null,
                        onLongPressEnd: (_) => dragPosition = null,
                        onLongPressMoveUpdate: locked
                            ? null
                            : (details) {
                                final origin = dragPosition;
                                if (origin == null) return;
                                final next = origin + details.offsetFromOrigin;
                                final time =
                                    ((next.dx - plot.left) / plot.width * end)
                                        .round();
                                final depth = depths.reduce(
                                  (a, b) =>
                                      ((a -
                                                  (next.dy - plot.top) /
                                                      plot.height *
                                                      depths.last)
                                              .abs() <=
                                          (b -
                                                  (next.dy - plot.top) /
                                                      plot.height *
                                                      depths.last)
                                              .abs())
                                      ? a
                                      : b,
                                );
                                _move(i, time, depth);
                              },
                        child: IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: selected == i
                                ? color.withValues(alpha: .18)
                                : null,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            fixedSize: const Size.square(44),
                          ),
                          onPressed: locked
                              ? null
                              : () => setState(() => selected = i),
                          icon: Icon(
                            selected == i
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: color,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter({
    required this.positions,
    required this.plot,
    required this.color,
    required this.depths,
    required this.end,
    required this.textColor,
    required this.selection,
    required this.example,
    required this.exampleColor,
    required this.exampleProgress,
  });
  final List<Offset> positions;
  final Rect plot;
  final Color color, textColor;
  final List<int> depths;
  final int end, selection;
  final List<Offset>? example;
  final Color exampleColor;
  final double exampleProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = textColor.withValues(alpha: .2)
      ..strokeWidth = 1;
    void label(String text, Offset offset) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: textColor, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, offset);
    }

    for (final depth in depths) {
      final y = plot.top + depth / depths.last * plot.height;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      label('$depth m', Offset(0, y - 7));
    }
    for (final time in {0, end ~/ 4, end ~/ 2, end * 3 ~/ 4, end}) {
      final x = plot.left + time / end * plot.width;
      label('$time', Offset(x - 5, plot.bottom + 7));
    }
    label('Temps (min)', Offset(plot.center.dx - 30, plot.bottom + 21));
    final active = positions[selection + 1];
    canvas.drawLine(
      Offset(active.dx, plot.top),
      Offset(active.dx, plot.bottom),
      grid,
    );

    Path trace(List<Offset> line) {
      final path = Path()..moveTo(line.first.dx, line.first.dy);
      for (final point in line.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      return path;
    }

    final path = trace(positions);
    canvas.drawPath(
      Path.from(path)..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .28), color.withValues(alpha: .04)],
        ).createShader(plot),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3,
    );
    if (example case final line?) {
      final paint = Paint()
        ..color = exampleColor
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke;
      for (final metric in trace(line).computeMetrics()) {
        final end = metric.length * exampleProgress;
        for (double offset = 0; offset < end; offset += 10) {
          canvas.drawPath(
            metric.extractPath(offset, (offset + 5).clamp(0, end)),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ProfilePainter oldDelegate) => true;
}
