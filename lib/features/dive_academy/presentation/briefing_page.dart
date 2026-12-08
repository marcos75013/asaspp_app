import 'package:flutter/material.dart';
import 'academy_activity_header.dart';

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
  final openExamples = <String>{};
  final correctionHeading = GlobalKey();
  final scroll = ScrollController();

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
    scroll.dispose();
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
    if (!mounted || clubChanged) return;
    setState(() => result = graded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final anchor = correctionHeading.currentContext;
      if (anchor == null || !mounted || clubChanged || result != graded) return;
      Scrollable.ensureVisible(
        anchor,
        alignment: .12,
        duration: MediaQuery.disableAnimationsOf(anchor)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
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
    openExamples.clear();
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
    final base = PulseTheme.build(Theme.of(context).brightness);
    final dark = base.brightness == Brightness.dark;
    final water = Color(dark ? 0xFF0A1D2B : 0xFFEDF8F9);
    final accent = Color(dark ? 0xFF63E4D2 : 0xFF00695F);
    final theme = base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        onPrimary: Color(dark ? 0xFF062E30 : 0xFFFFFFFF),
        surface: Color(dark ? 0xFF132D3F : 0xFFFFFFFF),
        outlineVariant: Color(dark ? 0xFF365966 : 0xFFBEDADD),
      ),
    );
    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: water,
        appBar: AcademyActivityHeader(
          title: 'Organise ton briefing',
          backgroundColor: water,
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1, -1.15),
              radius: 1.4,
              colors: [Color(dark ? 0xFF174653 : 0xFFD8F4EF), water],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: clubChanged
                    ? const Text(
                        'Le club actif a changé. Reviens à ton accueil.',
                      )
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
      ),
    );
  }

  Widget _game(ThemeData theme) {
    final colors = PulseAccent.teal.colors(theme.brightness);
    final graded = result;
    final examples = Map<String, String>.from(scenario['examples'] ?? {});
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return ReorderableListView(
      scrollController: scroll,
      padding: PulseTheme.pagePadding,
      buildDefaultDragHandles: false,
      onReorder: (from, to) {
        if (!busy) _move(from, to > from ? to - 1 : to);
      },
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.exerciseId == null ? 'DIVE ACADEMY' : 'RÉVISION',
                  style: theme.textTheme.labelMedium?.copyWith(
                    letterSpacing: 1.3,
                  ),
                ),
              ),
              Text(
                'N2–N4',
                style: TextStyle(
                  color: colors.foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                end: graded == null
                    ? 0.0
                    : (graded['satisfied'] as int) / (graded['total'] as int),
              ),
              duration: motion,
              builder: (_, progress, _) => LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                semanticsLabel: 'Repères respectés',
                backgroundColor: theme.colorScheme.outlineVariant,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Construis ton briefing',
            style: TextStyle(
              fontSize: 28,
              height: 1.12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          if (scenarios.length > 1)
            DropdownButtonFormField<int>(
              initialValue: variant,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Situation'),
              onChanged: busy
                  ? null
                  : (index) {
                      if (index != null && index != variant) _select(index);
                    },
              items: [
                for (final (index, item) in scenarios.indexed)
                  DropdownMenuItem(value: index, child: Text(item['title'])),
              ],
            )
          else
            Text(scenario['title'], style: theme.textTheme.titleMedium),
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
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 50),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
            onPressed: busy ? null : _verify,
            child: Text(
              busy
                  ? 'Vérification…'
                  : failed
                  ? 'Réessayer'
                  : 'Valider le briefing',
            ),
          ),
          if (graded != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () {
                      _select(variant);
                      if (scroll.hasClients) scroll.jumpTo(0);
                    },
              child: const Text('Rejouer'),
            ),
            const SizedBox(height: 16),
            _correction(theme, graded, examples),
          ],
          const SizedBox(height: 12),
          Text(
            'Scénario fictif · Exercice en cours de validation pédagogique.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      children: [
        for (final (index, card) in cards.indexed)
          _card(theme, motion, index, card, examples[card['id']]),
      ],
    );
  }

  Widget _correction(
    ThemeData theme,
    Json graded,
    Map<String, String> examples,
  ) {
    final colors = theme.colorScheme;
    final correct = graded['satisfied'] == graded['total'];
    final labels = {for (final card in cards) card['id']: card['label']};
    final suggested = List<String>.from(graded['suggestedOrder'] ?? []);
    final rules = List<Json>.from(graded['toReview']);
    return Card(
      color: colors.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              key: correctionHeading,
              header: true,
              liveRegion: true,
              child: Text(
                'Correction du briefing',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              correct
                  ? 'Ton briefing tient la route'
                  : "${graded['satisfied']} / ${graded['total']} repères respectés",
              style: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (rules.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('À revoir', style: theme.textTheme.titleSmall),
              for (final rule in rules)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('• ${rule['explanation']}'),
                ),
            ],
            if (suggested.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                correct
                    ? 'Le briefing que tu as construit'
                    : 'Un ordre possible',
                style: theme.textTheme.titleSmall,
              ),
              for (final (index, id) in suggested.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${index + 1}. ${labels[id]}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (examples[id] case final String example)
                        Text(
                          '« $example »',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(
    ThemeData theme,
    Duration motion,
    int index,
    Json card,
    String? example,
  ) {
    final colors = theme.colorScheme;
    final String id = card['id'];
    final String label = card['label'];
    final expanded = openExamples.contains(id);
    return Card(
      key: ValueKey((scenario['id'], id)),
      color: colors.surface,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ReorderableDelayedDragStartListener(
                  enabled: !busy,
                  index: index,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox(
                      width: 36,
                      height: 48,
                      child: Icon(Icons.drag_indicator, color: colors.primary),
                    ),
                  ),
                ),
                Expanded(
                  child: Semantics(
                    button: example != null,
                    expanded: example == null ? null : expanded,
                    child: InkWell(
                      onTap: example == null
                          ? null
                          : () => setState(() {
                              if (expanded) {
                                openExamples.remove(id);
                              } else {
                                openExamples.add(id);
                              }
                            }),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                label,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            if (example != null)
                              Icon(
                                expanded
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                size: 20,
                                color: colors.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 42,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: 'Monter $label',
                  onPressed: busy || index == 0
                      ? null
                      : () => _move(index, index - 1),
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
                IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 42,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: 'Descendre $label',
                  onPressed: busy || index == cards.length - 1
                      ? null
                      : () => _move(index, index + 1),
                  icon: const Icon(Icons.keyboard_arrow_down),
                ),
              ],
            ),
            AnimatedSize(
              duration: motion,
              alignment: Alignment.topCenter,
              child: expanded && example != null
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(36, 0, 10, 10),
                      child: Text(
                        '« $example »',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}
