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
        'id': 'rencontre',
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

class _RevisionGame extends Fake implements AcademyGameApi {
  String? submitted;

  @override
  Future<Json> exerciseBoard(String game) async => {
    'contentVersion': 2,
    'questions': [
      {'id': 'rencontre', 'title': 'Fais connaissance'},
      {
        'id': 'briefing-inaudible',
        'title': 'Un briefing mal entendu',
        'speaker': 'Léa · N2',
        'dialogue': 'Je n’ai pas entendu le briefing.',
        'prompt': 'Que proposes-tu ?',
        'type': 'SINGLE',
        'options': [
          {'id': 'reprendre', 'label': 'Demandons de reprendre le passage.'},
          {'id': 'supposer', 'label': 'C’est pareil que d’habitude.'},
        ],
      },
    ],
  };

  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    expect(game, 'ma-palanquee');
    expect(version, 2);
    expect(answers['stepId'], 'briefing-inaudible');
    submitted = (answers['choices'] as List<String>).single;
    return {
      'correct': submitted == 'reprendre',
      'explanation': 'Vous pouvez demander une clarification.',
      'replies': [
        submitted == 'reprendre'
            ? 'Léa — Merci, je pourrai reformuler le passage.'
            : 'Léa — C’est ma première sortie ici.',
      ],
    };
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Retry, sélection multiple et bilan en ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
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
      expect(find.text('Thomas · N3'), findsOneWidget);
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
      expect(find.text('Sophie'), findsOneWidget);
      expect(find.text('Merci !'), findsOneWidget);
      await tester.tap(find.text('Voir mon bilan'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1 réponses justes'), findsOneWidget);
    });
  }
  testWidgets('Une révision ouvre la scène ciblée et affiche sa réplique', (
    tester,
  ) async {
    final api = _RevisionGame();
    await tester.pumpWidget(
      MaterialApp(
        home: PalanqueePage(
          clubId: 1,
          exerciseId: 'briefing-inaudible',
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Un briefing mal entendu'), findsOneWidget);
    expect(find.text('Fais connaissance'), findsNothing);
    await tester.tap(find.text('Demandons de reprendre le passage.'));
    await tester.pump();
    await tester.tap(find.text('C’est pareil que d’habitude.'));
    await tester.pump();
    await tester.tap(find.text('Valider ma réponse'));
    await tester.pumpAndSettle();

    expect(api.submitted, 'supposer');
    expect(find.text('C’est ma première sortie ici.'), findsOneWidget);
    expect(find.text('Merci, je pourrai reformuler le passage.'), findsNothing);
    expect(find.text('À retenir'), findsOneWidget);
  });
}
