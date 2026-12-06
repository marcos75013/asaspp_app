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
  bool get computer => widget.game == InstrumentGame.computer;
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
      if (!mounted || switched) return;
      feedback = result;
      if (result['correct'] == true) score++;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _advance() {
    if (scroll.hasClients) scroll.jumpTo(0);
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
    final base = PulseTheme.build(Theme.of(context).brightness);
    final dark = base.brightness == Brightness.dark;
    final water = Color(dark ? 0xFF0A1D2B : 0xFFEAF7F8);
    final accent = Color(dark ? 0xFF63E4D2 : 0xFF00695F);
    final theme = computer
        ? base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: accent,
              onPrimary: Color(dark ? 0xFF062E30 : 0xFFFFFFFF),
              surface: Color(dark ? 0xFF132D3F : 0xFFFFFFFF),
              outlineVariant: Color(dark ? 0xFF365966 : 0xFFBEDADD),
            ),
          )
        : base;
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: computer ? water : null,
        appBar: AppBar(
          title: Text(widget.game.title),
          backgroundColor: computer ? water : null,
          scrolledUnderElevation: computer ? 0 : null,
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: computer
                ? RadialGradient(
                    center: const Alignment(1, -1.2),
                    radius: 1.4,
                    colors: [Color(dark ? 0xFF174653 : 0xFFD8F4EF), water],
                  )
                : null,
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: switched
                    ? const Text(
                        'Le club actif a changé. Reviens à ton accueil.',
                      )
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
                          if (computer)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.exerciseId == null
                                        ? 'DIVE ACADEMY'
                                        : 'RÉVISION',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(letterSpacing: 1.3),
                                  ),
                                ),
                                Text(
                                  'N2–N3',
                                  style: TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            )
                          else
                            const Text('EXERCICE FICTIF · N2–N3'),
                          const SizedBox(height: 10),
                          if (computer)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                  end:
                                      (index + (feedback == null ? 0 : 1)) /
                                      rounds.length,
                                ),
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 280),
                                builder: (_, progress, _) =>
                                    LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 5,
                                      backgroundColor:
                                          theme.colorScheme.outlineVariant,
                                      semanticsLabel: 'Questions vérifiées',
                                    ),
                              ),
                            )
                          else
                            LinearProgressIndicator(
                              value:
                                  (index + (feedback == null ? 0 : 1)) /
                                  rounds.length,
                            ),
                          const SizedBox(height: 16),
                          if (index == rounds.length) ...[
                            Text(
                              'Ton bilan',
                              style: computer
                                  ? const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                    )
                                  : theme.textTheme.headlineMedium,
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
      ),
    );
  }

  List<Widget> _round(ThemeData theme) {
    final round = rounds[index];
    final tiles = List<Json>.from(round['tiles']);
    final locked = busy || feedback != null;
    final topic = round['theme'] as Json?;
    final correctZone = feedback?['correctZone'] as String?;
    final colors = theme.colorScheme;
    final actionStyle = computer
        ? FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          )
        : null;
    return [
      Text(
        'Question ${index + 1} sur ${rounds.length}',
        style: computer
            ? TextStyle(color: colors.primary, fontWeight: FontWeight.w700)
            : null,
      ),
      if (computer) ...[
        const SizedBox(height: 4),
        const Text(
          'Lis ton ordinateur',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            height: 1.12,
          ),
        ),
      ],
      const SizedBox(height: 8),
      Semantics(
        header: true,
        child: Text(round['prompt'], style: theme.textTheme.titleLarge),
      ),
      const SizedBox(height: 14),
      if (computer) ...[
        _Display(
          tiles: tiles,
          selected: selected,
          correctZone: correctZone,
          onSelect: locked ? null : _select,
        ),
        const SizedBox(height: 10),
      ] else ...[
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
            color: computer
                ? (feedback!['correct'] == true
                      ? PulseAccent.teal.colors(theme.brightness).background
                      : colors.errorContainer)
                : null,
            child: ListTile(
              title: Text(feedback!['correct'] ? 'Bonne réponse' : 'À revoir'),
              subtitle: Text(feedback!['explanation']),
            ),
          ),
        ),
        FilledButton(
          style: actionStyle,
          onPressed: _advance,
          child: Text(
            index + 1 == rounds.length ? 'Voir mon bilan' : 'Continuer',
          ),
        ),
      ] else
        FilledButton(
          style: actionStyle,
          onPressed: locked || selected == null ? null : _check,
          child: Text(busy ? 'Vérification…' : 'Vérifier'),
        ),
      if (topic != null) ...[
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color: PulseAccent.teal.colors(theme.brightness).background,
            borderRadius: BorderRadius.circular(14),
          ),
          child: ExpansionTile(
            key: PageStorageKey(topic['title']),
            shape: const RoundedRectangleBorder(),
            collapsedShape: const RoundedRectangleBorder(),
            leading: Icon(Icons.lightbulb_outline, color: colors.primary),
            title: Text(topic['title'], style: theme.textTheme.titleSmall),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            children: [Text(topic['explanation'])],
          ),
        ),
      ],
      const SizedBox(height: 12),
      Text(
        widget.game == InstrumentGame.dtr
            ? 'Durées imposées par le scénario. Usage pédagogique uniquement.'
            : 'Écran fictif · Entraînement à la lecture',
        style: theme.textTheme.bodySmall,
      ),
    ];
  }
}

class _Display extends StatelessWidget {
  const _Display({
    required this.tiles,
    required this.selected,
    required this.correctZone,
    required this.onSelect,
  });

  final List<Json> tiles;
  final String? selected, correctZone;
  final ValueChanged<String>? onSelect;

  static const _lcd = Color(0xFFC7DDD0);
  static const _ink = Color(0xFF173B33);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF285561), Color(0xFF112630)],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFF567886), width: 2),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF10272B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF75918F), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Material(
            color: _lcd,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scaled = MediaQuery.textScalerOf(context).scale(16);
                final columns = constraints.maxWidth / (scaled / 16) < 188
                    ? 1
                    : 2;
                return Table(
                  border: const TableBorder(
                    horizontalInside: BorderSide(color: Color(0x6790A79B)),
                    verticalInside: BorderSide(color: Color(0x6790A79B)),
                  ),
                  defaultVerticalAlignment:
                      TableCellVerticalAlignment.intrinsicHeight,
                  children: [
                    for (var start = 0; start < tiles.length; start += columns)
                      TableRow(
                        children: [
                          for (var offset = 0; offset < columns; offset++)
                            if (start + offset < tiles.length)
                              _zone(context, tiles[start + offset])
                            else
                              const SizedBox.shrink(),
                        ],
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );

  Widget _zone(BuildContext context, Json tile) {
    final active = selected == tile['id'];
    final correct = correctZone == tile['id'];
    final wrong = correctZone != null && active && !correct;
    final tone = correct
        ? const Color(0xFF81DCC5)
        : wrong
        ? const Color(0xFFF2CDB2)
        : active
        ? const Color(0xFFA8DFC9)
        : _lcd;
    return Semantics(
      selected: active,
      label: correct
          ? 'Bonne zone'
          : wrong
          ? 'Zone choisie, incorrecte'
          : null,
      child: Ink(
        color: tone,
        child: InkWell(
          onTap: onSelect == null ? null : () => onSelect!(tile['id']),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tile['label'],
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 11,
                          letterSpacing: .6,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    ExcludeSemantics(
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: correct || active
                            ? Icon(
                                correct
                                    ? Icons.check_circle_outline
                                    : wrong
                                    ? Icons.close
                                    : Icons.radio_button_checked,
                                color: _ink,
                                size: 15,
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  tile['value'],
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 21,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
