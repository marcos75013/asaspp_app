import 'package:flutter/material.dart';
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
  Json? board, result;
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
    super.dispose();
  }

  void _reset() {
    positions.clear();
    for (final point in points) {
      positions[point['id']] = Map<String, dynamic>.from(point['initial']);
    }
    selected = 0;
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
      board = data;
      _reset();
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
        {'positions': positions},
      );
      if (mounted && !switched) result = feedback;
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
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
      failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Profil de plongée')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: switched
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : board == null
                  ? (failed
                        ? TextButton(
                            onPressed: _load,
                            child: const Text(
                              'Chargement impossible · Réessayer',
                            ),
                          )
                        : const CircularProgressIndicator())
                  : ListView(
                      padding: PulseTheme.pagePadding,
                      children: [
                        Text(
                          board!['title'],
                          style: theme.textTheme.headlineMedium,
                        ),
                        const Text('Scénario fictif · N2–N3'),
                        const Text(
                          'Maintiens un point pour le déplacer, ou utilise les commandes sous le graphique.',
                        ),
                        const SizedBox(height: 12),
                        for (final instruction in List<String>.from(
                          board!['instructions'],
                        ))
                          Text('• $instruction'),
                        const SizedBox(height: 14),
                        _graph(theme),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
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
                        ..._controls(),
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
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              '${result!['score']} / ${result!['total']} contraintes respectées',
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          for (final check in List<Json>.from(
                            result!['checks'],
                          ))
                            ListTile(
                              leading: Icon(
                                check['correct']
                                    ? Icons.check_circle_outline
                                    : Icons.info_outline,
                                semanticLabel: check['correct']
                                    ? 'Respectée'
                                    : 'À corriger',
                              ),
                              title: Text(check['label']),
                              subtitle: Text(check['explanation']),
                            ),
                          FilledButton(
                            onPressed: () => setState(() {
                              result = null;
                              failed = false;
                            }),
                            child: const Text('Ajuster mes points'),
                          ),
                          TextButton(
                            onPressed: () => setState(_reset),
                            child: const Text('Recommencer'),
                          ),
                        ],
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
    final color = PulseAccent.teal.colors(theme.brightness).foreground;
    final end = board!['endTime'] as int;
    return SizedBox(
      height: 250,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final plot = Rect.fromLTWH(38, 20, constraints.maxWidth - 54, 195);
          Offset location(int time, int depth) => Offset(
            plot.left + time / end * plot.width,
            plot.top + depth / depths.last * plot.height,
          );
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ProfilePainter(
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
                    end: end,
                    textColor: theme.colorScheme.onSurface,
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
                      onLongPressEnd: (_) => dragPosition = null,
                      onLongPressMoveUpdate: locked
                          ? null
                          : (details) {
                              final next =
                                  dragPosition! + details.offsetFromOrigin;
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
  });
  final List<Offset> positions;
  final Rect plot;
  final Color color, textColor;
  final List<int> depths;
  final int end;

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
    for (final time in [0, 10, 20, end]) {
      final x = plot.left + time / end * plot.width;
      label('$time', Offset(x - 5, plot.bottom + 7));
    }
    label('Temps (min)', Offset(plot.center.dx - 30, plot.bottom + 21));
    final path = Path()..moveTo(positions.first.dx, positions.first.dy);
    for (final point in positions.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _ProfilePainter oldDelegate) => true;
}
