import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/palanquee_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _DraftGame extends Fake implements AcademyGameApi {
  Set<String>? submitted;
  bool offline = true;

  @override
  Future<Json> resume() async {
    if (offline) throw StateError('offline');
    return {
      'id': 'demo',
      'total': 1,
      'answered': 0,
      'score': 0,
      'next': {
        'id': 'introduction',
        'type': 'MULTIPLE',
        'speaker': 'Sophie',
        'dialogue': 'Bonjour !',
        'prompt': 'Que demandes-tu ?',
        'options': [
          {'id': 'a', 'label': 'Son expérience'},
          {'id': 'b', 'label': 'Ses envies'},
        ],
      },
    };
  }

  @override
  Future<Json> answer(String id, String step, Set<String> selected) async {
    submitted = Set.of(selected);
    return {
      'id': id,
      'total': 1,
      'answered': 1,
      'next': null,
      'score': 1,
      'feedback': {
        'correct': true,
        'explanation': 'Dialogue terminé.',
        'replies': ['Sophie — Merci !'],
      },
    };
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Retry, sélection multiple et bilan en ${brightness.name}', (
      tester,
    ) async {
      final api = _DraftGame();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: PalanqueePage(clubId: 1, api: api),
        ),
      );
      await tester.pumpAndSettle();
      api.offline = false;
      await tester.tap(find.text('Recharger la tentative'));
      await tester.pumpAndSettle();
      final submit = find.widgetWithText(FilledButton, 'Poser les questions');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      for (final label in [
        'Son expérience',
        'Ses envies',
        'Poser les questions',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(api.submitted, {'a', 'b'});
      expect(find.text('Sophie — Merci !'), findsOneWidget);
      await tester.tap(find.text('Voir mon bilan'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1 réponses justes'), findsOneWidget);
    });
  }
}
