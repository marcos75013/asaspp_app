import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/quiz/data/member_quiz.dart';
import 'package:asaspp_app/features/quiz/data/member_quiz_api_service.dart';
import 'package:asaspp_app/features/quiz/presentation/pages/quiz_game_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _explanation = 'Le texte renseigné par le club.';

class _QuizApi extends MemberQuizApiService {
  final int explainedQuestion;
  _QuizApi(this.explainedQuestion) : super(ApiClient(AuthStorage()));
  final submissions = <Map<int, int>>[];
  @override
  Future<MemberQuizResult> submit(
    MemberQuiz quiz,
    Map<int, int> answers,
  ) async {
    submissions.add(Map.of(answers));
    return MemberQuizResult.fromJson({
      'score': 50,
      'passed': false,
      'correctAnswers': 1,
      'totalQuestions': 2,
      'corrections': [
        for (final index in [8, 3])
          {
            'questionIndex': index,
            'correctChoiceIndex': 22,
            'explanation': index == explainedQuestion
                ? '  $_explanation  '
                : '  ',
          },
      ],
    });
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Sélection, validation, résultat, revue et reprise en $brightness',
      (tester) async {
        final explainedQuestion = brightness == Brightness.dark ? 3 : 8;
        final api = _QuizApi(explainedQuestion);
        final quiz = MemberQuiz(
          id: 7,
          title: 'Plongée — Niveau 2',
          description: '',
          passingScore: 70,
          questions: [
            for (final index in [3, 8])
              MemberQuizQuestion(
                index: index,
                text: 'Question $index',
                choices: const [
                  MemberQuizChoice(index: 12, text: 'Premier choix'),
                  MemberQuizChoice(index: 22, text: 'Second choix'),
                ],
              ),
          ],
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: QuizGamePage(quiz: quiz, api: api),
          ),
        );
        final validate = find.widgetWithText(
          FilledButton,
          'Valider ma réponse',
        );
        expect(tester.widget<FilledButton>(validate).onPressed, isNull);
        await tester.tap(find.text('Premier choix'));
        await tester.tap(find.text('Second choix'));
        await tester.pump();
        await tester.tap(validate);
        await tester.pumpAndSettle();
        expect(find.text('Question 8'), findsOneWidget);
        expect(tester.widget<FilledButton>(validate).onPressed, isNull);
        await tester.tap(find.text('Premier choix'));
        await tester.pump();
        await tester.tap(validate);
        await tester.pumpAndSettle();
        expect(api.submissions, [
          {3: 22, 8: 12},
        ]);
        expect(find.text('50%'), findsOneWidget);
        final review = find.text('Revoir mes réponses');
        await tester.ensureVisible(review);
        await tester.pumpAndSettle();
        await tester.tap(review);
        await tester.pumpAndSettle();
        expect(find.text('Second choix'), findsNWidgets(2));
        expect(find.text('Premier choix'), findsOneWidget);
        expect(find.text('Ta réponse est correcte'), findsOneWidget);
        expect(find.text('Ta réponse est incorrecte'), findsOneWidget);
        expect(find.text('Bonne réponse'), findsOneWidget);
        expect(find.text('Explication'), findsOneWidget);
        final explainedCard = find.widgetWithText(
          Card,
          'Question $explainedQuestion',
        );
        final note = find.descendant(
          of: explainedCard,
          matching: find.text(_explanation),
        );
        final correct = find.descendant(
          of: explainedCard,
          matching: find.text('Second choix'),
        );
        expect(note, findsOneWidget);
        expect(
          tester.getTopLeft(note).dy,
          greaterThan(tester.getBottomLeft(correct).dy),
        );
        final expectedGreen = brightness == Brightness.dark
            ? const Color(0xff78dca3)
            : const Color(0xff116239);
        final expectedRed = brightness == Brightness.dark
            ? const Color(0xffff9aa5)
            : const Color(0xffab2337);
        expect(
          tester
              .widgetList<Text>(find.text('Second choix'))
              .map((t) => t.style?.color),
          everyElement(expectedGreen),
        );
        expect(
          tester.widget<Text>(find.text('Premier choix')).style?.color,
          expectedRed,
        );
        await tester.tap(find.text('Mes erreurs'));
        await tester.pumpAndSettle();
        expect(find.text('Question 8'), findsOneWidget);
        expect(find.text('Question 3'), findsNothing);
        expect(find.text('Bonne réponse'), findsOneWidget);
        expect(find.text('Ta réponse est incorrecte'), findsOneWidget);
        expect(
          find.text(_explanation),
          explainedQuestion == 8 ? findsOneWidget : findsNothing,
        );
        await tester.tap(find.text('Mes erreurs'));
        await tester.pumpAndSettle();
        expect(find.text('Question 3'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Rejouer'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rejouer'));
        await tester.pumpAndSettle();
        expect(find.text('Question 3'), findsOneWidget);
        expect(tester.widget<FilledButton>(validate).onPressed, isNull);
      },
    );
  }
}
