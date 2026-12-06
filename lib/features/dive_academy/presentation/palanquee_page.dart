import 'package:flutter/material.dart';

import '../../../core/storage/auth_storage.dart';
import '../data/academy_game_api.dart';

class PalanqueePage extends StatefulWidget {
  const PalanqueePage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;

  @override
  State<PalanqueePage> createState() => _PalanqueePageState();
}

class _PalanqueePageState extends State<PalanqueePage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final selected = <String>{};
  Json? attempt;
  bool busy = true;
  bool failed = false;
  bool feedback = false;
  bool clubChanged = false;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_changed);
    _load(_resume);
  }

  void _changed() => setState(() => clubChanged = true);

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_changed);
    super.dispose();
  }

  Future<Json> _resume() async {
    if (widget.exerciseId == null) return api.resume();
    final board = await api.exerciseBoard('ma-palanquee');
    return {
      'next': exerciseItems(board, 'questions', widget.exerciseId).single,
      'total': 1,
      'answered': 0,
      'contentVersion': board['contentVersion'],
    };
  }

  Future<Json> _answer(Json state, String step) async {
    if (widget.exerciseId == null) {
      return api.answer(state['id'], step, selected);
    }
    final result = await api.checkExercise(
      'ma-palanquee',
      state['contentVersion'],
      {'stepId': step, 'choices': selected.toList()},
    );
    return {
      'total': 1,
      'answered': 1,
      'score': result['correct'] == true ? 1 : 0,
      'feedback': result,
    };
  }

  Future<void> _load(Future<Json> Function() action) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await action();
      if (!mounted || clubChanged) return;
      setState(() {
        attempt = result;
        feedback = result['feedback'] != null;
        selected.clear();
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final dark = base.brightness == Brightness.dark;
    final colors = base.colorScheme.copyWith(
      primary: Color(dark ? 0xFF61E3D0 : 0xFF006B60),
      onPrimary: Color(dark ? 0xFF062C2E : 0xFFFFFFFF),
      primaryContainer: Color(dark ? 0xFF163F44 : 0xFFD4F5EE),
      surface: Color(dark ? 0xFF132D3F : 0xFFFFFFFF),
      onSurface: Color(dark ? 0xFFE9F7FA : 0xFF112E3A),
      onSurfaceVariant: Color(dark ? 0xFFA8C5CF : 0xFF42616B),
      outlineVariant: Color(dark ? 0xFF305365 : 0xFFB8D5DB),
    );
    final water = Color(dark ? 0xFF0A1D2B : 0xFFF0F9FA);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);
    return Theme(
      data: base.copyWith(colorScheme: colors),
      child: Scaffold(
        backgroundColor: water,
        appBar: AppBar(
          title: const Text('Ma palanquée'),
          centerTitle: false,
          backgroundColor: water,
          foregroundColor: colors.onSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.9, -1.2),
              radius: 1.15,
              colors: [Color(dark ? 0xFF123B48 : 0xFFD8F4EE), water],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 596),
                child: Builder(
                  builder: (context) => clubChanged
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Le club actif a changé. Reviens à ton accueil.',
                          ),
                        )
                      : attempt == null && busy
                      ? const Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Chargement du jeu',
                          ),
                        )
                      : attempt == null
                      ? _unavailable()
                      : _game(context, colors, water, motion),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _unavailable() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('La tentative est indisponible.'),
      TextButton(
        onPressed: () => _load(_resume),
        child: const Text('Recharger la tentative'),
      ),
    ],
  );

  Widget _game(
    BuildContext context,
    ColorScheme colors,
    Color water,
    Duration motion,
  ) {
    final state = attempt!;
    final step = state['next'] as Json?;
    final report = state['feedback'] as Json?;
    final done = step == null;
    final answered = state['answered'] as int;
    final total = state['total'] as int;
    final showingFeedback = feedback && report != null;
    final phase = showingFeedback
        ? 'feedback'
        : done
        ? 'summary'
        : step['id'];
    final style = Theme.of(context).textTheme;
    late final String action;
    late final VoidCallback? onAction;
    late final List<Widget> scene;
    if (showingFeedback) {
      action = done ? 'Voir mon bilan' : 'Continuer';
      onAction = () => setState(() => feedback = false);
      scene = _feedbackScene(style, colors, report, motion);
    } else if (done) {
      action = 'Rejouer';
      onAction = () => _load(
        () => widget.exerciseId == null ? api.restart(state['id']) : _resume(),
      );
      scene = [
        _SceneHeading(
          title: 'Débrief de la palanquée',
          detail: "${state['score']} / $total réponses justes",
          icon: Icons.flag_outlined,
        ),
      ];
    } else {
      action = answered == 0 && step['type'] == 'MULTIPLE'
          ? 'Poser les questions'
          : 'Valider ma réponse';
      onAction = selected.isEmpty
          ? null
          : () => _load(() => _answer(state, step['id']));
      scene = _dialogueScene(style, colors, step, answered, total, motion);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.exerciseId == null ? 'DIVE ACADEMY' : 'RÉVISION',
                      style: style.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'N2–N4',
                    style: style.labelLarge?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Semantics(
                label: 'Progression du dialogue. $answered sur $total.',
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      for (int i = 0; i < total; i++)
                        Expanded(
                          child: AnimatedContainer(
                            duration: motion,
                            height: 5,
                            margin: EdgeInsets.only(
                              right: i + 1 == total ? 0 : 5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: i < answered
                                  ? colors.primary
                                  : i == answered
                                  ? Color.lerp(
                                      colors.outlineVariant,
                                      colors.primary,
                                      .55,
                                    )
                                  : colors.outlineVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: motion,
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, .035),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: ListView(
              key: ValueKey(phase),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              children: scene,
            ),
          ),
        ),
        ColoredBox(
          color: water,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (failed)
                  TextButton(
                    onPressed: () => _load(_resume),
                    child: const Text('Recharger la tentative'),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : onAction,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: style.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(
                      busy ? 'Chargement…' : action,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Équipiers fictifs · En cours de validation pédagogique',
                  textAlign: TextAlign.center,
                  style: style.bodySmall?.copyWith(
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

  List<Widget> _dialogueScene(
    TextTheme style,
    ColorScheme colors,
    Json step,
    int answered,
    int total,
    Duration motion,
  ) {
    final multiple = step['type'] == 'MULTIPLE';
    final firstMeeting = step['id'] == 'rencontre';
    return [
      Semantics(
        header: true,
        child: Text(
          step['title'] as String? ??
              (answered == 0 && multiple
                  ? 'Fais connaissance'
                  : 'Poursuis le dialogue'),
          style: style.headlineMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w900,
            letterSpacing: -.7,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Échange ${answered + 1} sur $total',
        style: style.labelMedium?.copyWith(color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: 16),
      _CrewCard(speaker: step['speaker'], line: step['dialogue'], active: true),
      if (firstMeeting) ...[
        const SizedBox(height: 8),
        const _CrewCard(speaker: 'Thomas · N3', line: 'Équipier de Sophie'),
      ],
      const SizedBox(height: 16),
      Text(
        step['prompt'],
        style: style.titleMedium?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      if (multiple)
        Text(
          'Plusieurs choix possibles.',
          style: style.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
      const SizedBox(height: 10),
      for (final option in step['options'])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _AnswerChoice(
            label: option['label'],
            selected: selected.contains(option['id']),
            multiple: multiple,
            motion: motion,
            onTap: busy
                ? null
                : () => setState(() {
                    if (!multiple) selected.clear();
                    if (!selected.add(option['id'])) {
                      selected.remove(option['id']);
                    }
                  }),
          ),
        ),
    ];
  }

  List<Widget> _feedbackScene(
    TextTheme style,
    ColorScheme colors,
    Json report,
    Duration motion,
  ) {
    final correct = report['correct'] == true;
    final replies = List<String>.from(report['replies']);
    return [
      Semantics(
        header: true,
        child: Text(
          'Retour sur ta réponse',
          style: style.headlineMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w900,
            letterSpacing: -.7,
          ),
        ),
      ),
      const SizedBox(height: 14),
      for (final (index, reply) in replies.indexed)
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration:
              motion +
              (motion == Duration.zero
                  ? Duration.zero
                  : Duration(milliseconds: index * 75)),
          curve: Curves.easeOutCubic,
          builder: (_, value, child) => Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, (1 - value) * 10),
              child: child,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _CrewCard.reply(reply),
          ),
        ),
      const SizedBox(height: 4),
      Semantics(
        liveRegion: true,
        child: _SceneHeading(
          title: correct ? 'Bien vu !' : 'À retenir',
          detail: report['explanation'],
          icon: correct ? Icons.check_rounded : Icons.lightbulb_outline_rounded,
          celebrate: correct,
        ),
      ),
    ];
  }
}

class _CrewCard extends StatelessWidget {
  const _CrewCard({
    required this.speaker,
    required this.line,
    this.active = false,
  });

  factory _CrewCard.reply(String text) {
    const separator = ' — ';
    final index = text.indexOf(separator);
    return _CrewCard(
      speaker: index < 0 ? 'Palanquée' : text.substring(0, index),
      line: index < 0 ? text : text.substring(index + separator.length),
      active: true,
    );
  }

  final String speaker;
  final String line;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: colors.surface,
        gradient: active
            ? LinearGradient(colors: [colors.surface, colors.primaryContainer])
            : null,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.primary,
              child: Text(
                speaker.isEmpty ? '?' : speaker[0],
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    speaker,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(line, style: TextStyle(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerChoice extends StatelessWidget {
  const _AnswerChoice({
    required this.label,
    required this.selected,
    required this.multiple,
    required this.motion,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool multiple;
  final Duration motion;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(13);
    return MergeSemantics(
      child: Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: !multiple,
        child: AnimatedContainer(
          duration: motion,
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer : colors.surface,
            borderRadius: radius,
            border: Border.all(
              color: selected ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 9, 12, 9),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          color: colors.primary,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(color: colors.onSurface),
                        ),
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
}

class _SceneHeading extends StatelessWidget {
  const _SceneHeading({
    required this.title,
    required this.detail,
    required this.icon,
    this.celebrate = false,
  });

  final String title;
  final String detail;
  final IconData icon;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: celebrate ? .72 : 1, end: 1),
              duration: celebrate && !MediaQuery.disableAnimationsOf(context)
                  ? const Duration(milliseconds: 420)
                  : Duration.zero,
              curve: Curves.easeOutBack,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: CircleAvatar(
                radius: 21,
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                child: Icon(icon, size: 22),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    detail,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
