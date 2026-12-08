import 'package:flutter/material.dart';

import '../widgets/quiz_score_ring.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../data/member_quiz.dart';
import '../../data/member_quiz_api_service.dart';

class QuizGamePage extends StatefulWidget {
  final MemberQuiz quiz;
  final MemberQuizApiService? api;
  const QuizGamePage({super.key, required this.quiz, this.api});

  @override
  State<QuizGamePage> createState() => _QuizGamePageState();
}

class _QuizGamePageState extends State<QuizGamePage> {
  late final _api =
      widget.api ?? MemberQuizApiService(ApiClient(AuthStorage()));
  final Map<int, int> _answers = {};
  int _currentIndex = 0;
  int? _selected;
  bool _submitting = false;
  String? _error;
  MemberQuizResult? _result;

  Future<void> _validate() async {
    if (_selected == null || _submitting) return;
    final questions = widget.quiz.questions;
    _answers[questions[_currentIndex].index] = _selected!;
    if (_currentIndex + 1 < questions.length) {
      setState(() {
        _currentIndex++;
        _selected = null;
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await _api.submit(widget.quiz, _answers);
      if (mounted) setState(() => _result = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Résultat non enregistré. Réessaie de valider ta réponse.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _restart() => setState(() {
    _answers.clear();
    _result = null;
    _currentIndex = 0;
    _selected = null;
  });

  @override
  Widget build(BuildContext context) {
    final inherited = Theme.of(context);
    final theme = ThemeData.localize(
      PulseTheme.build(inherited.brightness),
      inherited.typography.englishLike,
    );
    final questions = widget.quiz.questions;
    final colors = theme.colorScheme;
    final accents = PulseTheme.headingGradient(theme.brightness).colors;
    final result = _result;
    final level = widget.quiz.levelNumber;
    final label = level == null ? widget.quiz.title : 'Niveau $level';
    final gradient = LinearGradient(
      colors: [accents.first, PulseTheme.blue, PulseTheme.purple],
    );
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 44,
          backgroundColor: theme.scaffoldBackgroundColor,
          leading: BackButton(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/quiz');
              }
            },
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: PulseTheme.pagePadding,
            children: [
              if (questions.isEmpty)
                const Text('Ce quiz ne contient aucune question.')
              else if (result == null) ...[
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: accents.last.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          label.toUpperCase(),
                          style: TextStyle(
                            color: accents.last,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    Text(
                      'Question ${_currentIndex + 1} sur ${questions.length}',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColoredBox(
                    color: colors.outlineVariant,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (_currentIndex + 1) / questions.length,
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(gradient: gradient),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  questions[_currentIndex].text,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 18),
                for (final (i, choice)
                    in questions[_currentIndex].choices.indexed)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    clipBehavior: Clip.antiAlias,
                    color: choice.index == _selected
                        ? Color.alphaBlend(
                            accents.first.withValues(alpha: .17),
                            colors.surface,
                          )
                        : colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: choice.index == _selected
                            ? accents.first
                            : colors.outlineVariant,
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      selected: choice.index == _selected,
                      selectedColor: accents.first,
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          i < 26 ? String.fromCharCode(65 + i) : '${i + 1}',
                        ),
                      ),
                      title: Text(
                        choice.text,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onTap: _submitting
                          ? null
                          : () => setState(() {
                              _selected = choice.index;
                              _error = null;
                            }),
                    ),
                  ),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: colors.error)),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: const Color(0xff00c9a7),
                    foregroundColor: const Color(0xff092c28),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _selected == null || _submitting
                      ? null
                      : _validate,
                  child: Text(
                    _submitting ? 'Enregistrement…' : 'Valider ma réponse',
                  ),
                ),
              ] else ...[
                const Center(child: Text('🏆', style: TextStyle(fontSize: 48))),
                const PulseGradientHeading(
                  prefix: 'Bien',
                  accent: 'joué !',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tu as terminé le quiz $label.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Center(
                  child: SizedBox.square(
                    dimension: 150,
                    child: Stack(
                      alignment: Alignment.center,
                      fit: StackFit.expand,
                      children: [
                        QuizScoreRing(
                          score: result.score,
                          track: colors.outlineVariant,
                          accent: accents.first,
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${result.score}%',
                              style: theme.textTheme.headlineLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text('Score final'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    for (final stat in [
                      (result.correctAnswers, 'Bonnes'),
                      (
                        result.totalQuestions - result.correctAnswers,
                        'Erreurs',
                      ),
                      (result.totalQuestions, 'Questions'),
                    ])
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Column(
                              children: [
                                Text(
                                  '${stat.$1}',
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: accents.first,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                Text(stat.$2, textAlign: TextAlign.center),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Card(
                  color: Color.alphaBlend(
                    accents.last.withValues(alpha: .16),
                    colors.surface,
                  ),
                  child: ListTile(
                    leading: Icon(
                      Icons.emoji_events_outlined,
                      color: accents.last,
                    ),
                    title: Text(
                      result.passed
                          ? 'Un pas de plus !'
                          : 'Continue à progresser.',
                    ),
                    subtitle: Text(
                      result.passed
                          ? 'Objectif atteint.'
                          : 'Objectif : ${widget.quiz.passingScore} %',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: PulseTheme.gradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Theme(
                          data: theme,
                          child: _ReviewPage(
                            questions: questions,
                            answers: _answers,
                            result: result,
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Revoir mes réponses'),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _restart,
                  child: const Text('Rejouer'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewPage extends StatefulWidget {
  final List<MemberQuizQuestion> questions;
  final Map<int, int> answers;
  final MemberQuizResult result;

  const _ReviewPage({
    required this.questions,
    required this.answers,
    required this.result,
  });

  @override
  State<_ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<_ReviewPage> {
  bool errorsOnly = false;

  @override
  Widget build(BuildContext context) {
    final visible = widget.questions.where((question) {
      if (!errorsOnly) return true;
      final correct =
          widget.result.correctionsByQuestion[question.index]?.correctIndex;
      final selected = widget.answers[question.index];
      return correct != null && selected != null && selected != correct;
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Mes réponses')),
      body: SafeArea(
        child: ListView(
          padding: PulseTheme.pagePadding,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilterChip(
                label: const Text('Mes erreurs'),
                selected: errorsOnly,
                onSelected: (value) => setState(() => errorsOnly = value),
              ),
            ),
            const SizedBox(height: 8),
            if (visible.isEmpty && errorsOnly)
              Text(
                widget.result.correctAnswers == widget.result.totalQuestions
                    ? 'Aucune erreur, tu as tout juste !'
                    : 'Le détail des erreurs est indisponible.',
              ),
            for (final question in visible)
              _ReviewCard(
                question: question,
                selectedIndex: widget.answers[question.index],
                correction: widget.result.correctionsByQuestion[question.index],
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final MemberQuizQuestion question;
  final int? selectedIndex;
  final MemberQuizCorrection? correction;

  const _ReviewCard({
    required this.question,
    required this.selectedIndex,
    required this.correction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final green = dark ? const Color(0xff78dca3) : const Color(0xff116239);
    final red = dark ? const Color(0xffff9aa5) : const Color(0xffab2337);
    final selected = question.choices
        .where((c) => c.index == selectedIndex)
        .firstOrNull;
    final correctIndex = correction?.correctIndex;
    final explanation = correction?.explanation;
    final correct = question.choices
        .where((c) => c.index == correctIndex)
        .firstOrNull;

    Widget answer(String label, String text, Color color, IconData icon) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(color: color),
                  ),
                  Text(
                    text,
                    style: theme.textTheme.bodyLarge?.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question.text, style: theme.textTheme.titleMedium),
            if (correct == null && selected != null)
              answer(
                'Ta réponse · corrigé indisponible',
                selected.text,
                theme.colorScheme.onSurface,
                Icons.info_outline,
              )
            else ...[
              if (selected != null && selected.index != correctIndex)
                answer(
                  'Ta réponse est incorrecte',
                  selected.text,
                  red,
                  Icons.cancel_outlined,
                ),
              if (correct != null)
                answer(
                  selectedIndex == correctIndex
                      ? 'Ta réponse est correcte'
                      : 'Bonne réponse',
                  correct.text,
                  green,
                  Icons.check_circle_outline,
                ),
              if (correct != null &&
                  explanation != null &&
                  explanation.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 32, top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Explication', style: theme.textTheme.labelLarge),
                      Text(explanation, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
