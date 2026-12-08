import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../notifications/presentation/widgets/club_alerts_scope.dart';
import '../../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../../notifications/presentation/pages/club_alerts_pages.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../../core/widgets/pulse_section_title.dart';
import '../../../../core/theme/pulse_theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../data/member_quiz.dart';
import '../../data/member_quiz_api_service.dart';

typedef QuizLaunch = ({
  MobileAssociationModel? association,
  ClubAlertsCubit? alerts,
});

class QuizPage extends StatefulWidget {
  const QuizPage({super.key, this.launch});
  final QuizLaunch? launch;
  static void open(BuildContext context) {
    final QuizLaunch launch = (
      association: context
          .read<ContextCubit?>()
          ?.state
          .context
          ?.currentAssociation,
      alerts: ClubAlertsScope.of(context),
    );
    context.push('/quiz', extra: launch);
  }

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late final MemberQuizApiService _api = MemberQuizApiService(
    ApiClient(AuthStorage()),
  );
  late Future<List<MemberQuiz>> _quizzes;

  @override
  void initState() {
    super.initState();
    _quizzes = _api.list();
  }

  void _reload() => setState(() => _quizzes = _api.list());

  @override
  Widget build(BuildContext context) {
    final inherited = Theme.of(context);
    final theme = ThemeData.localize(
      PulseTheme.build(inherited.brightness),
      inherited.typography.englishLike,
    );
    final club =
        widget.launch?.association ??
        context.watch<ContextCubit?>()?.state.context?.currentAssociation;
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Quiz',
          associationName: club?.associationName ?? 'MultiAsso',
          logoUrl: club?.logoUrl,
          leading: PulseHeaderAction(
            tooltip: 'Retour',
            icon: const BackButtonIcon(),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/home');
              }
            },
          ),
          actions: [ClubAlertsAction(alerts: widget.launch?.alerts)],
        ),
        body: SafeArea(
          child: FutureBuilder<List<MemberQuiz>>(
            future: _quizzes,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: _reload,
                    child: const Text(
                      'Impossible de charger les quiz. Réessayer.',
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final quizzes = [...snapshot.data!];
              final numbered = quizzes.every((q) => q.levelNumber != null);
              if (numbered) {
                quizzes.sort(
                  (a, b) => a.levelNumber!.compareTo(b.levelNumber!),
                );
              }
              final diving =
                  quizzes.isNotEmpty &&
                  quizzes.every(
                    (q) => q.title.toLowerCase().contains('plongée'),
                  );
              final accents = PulseTheme.headingGradient(
                theme.brightness,
              ).colors;
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  try {
                    await _quizzes;
                  } catch (_) {
                    /* FutureBuilder displays the failure. */
                  }
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: PulseTheme.pagePadding,
                  children: [
                    Text(
                      'LEARN & PLAY',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: accents.last,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    PulseGradientHeading(
                      prefix: 'Prêt à',
                      accent: diving ? 'plonger ?' : 'jouer ?',
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Choisis ton niveau et relève le défi.',
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: const BoxDecoration(
                        gradient: PulseTheme.gradient,
                        borderRadius: PulseTheme.cardRadius,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            diving
                                ? '🏆 Le défi du plongeur'
                                : '🏆 Le défi du club',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Apprends en t’amusant, à ton rythme.',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    PulseSectionTitle(
                      numbered && quizzes.isNotEmpty
                          ? 'Choisis ton niveau'
                          : 'Choisis un quiz',
                    ),
                    if (quizzes.isEmpty)
                      const Text('Aucun quiz publié pour le moment.'),
                    for (final (index, quiz) in quizzes.indexed)
                      Builder(
                        builder: (context) {
                          final levelIndex = quiz.levelNumber == null
                              ? index
                              : (quiz.levelNumber! - 1);
                          final palette = PulseAccent.values[levelIndex % 3]
                              .colors(theme.brightness);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            clipBehavior: Clip.antiAlias,
                            shape: PulseTheme.referenceCardShape(
                              theme.brightness,
                            ),
                            color: palette.background,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: Container(
                                alignment: Alignment.center,
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  (quiz.levelNumber ?? index + 1)
                                      .toString()
                                      .padLeft(2, '0'),
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: palette.foreground,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Text(
                                diving && quiz.levelNumber != null
                                    ? 'Niveau ${quiz.levelNumber}'
                                    : quiz.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                quiz.description.trim().isEmpty
                                    ? '${quiz.questions.length} questions'
                                    : quiz.description,
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () =>
                                  context.push('/quiz/game', extra: quiz),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
