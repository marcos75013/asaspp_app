import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/nitrox_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends Fake implements AcademyGameApi {
  bool failLoad = true;
  bool failCheck = true;
  final answers = <String>[];
  static const expected = ['0,32', '0.96', '33', 'corriger', 'non'];
  @override
  Future<Json> exerciseBoard(String game) async {
    expect(game, 'nitrox-challenge');
    if (failLoad) {
      failLoad = false;
      throw StateError('offline');
    }
    return {
      'contentVersion': 1,
      'checkedOn': '2026-12-05',
      'sources': <Json>[],
      'questions': [
        for (var i = 0; i < 5; i++)
          {
            'id': '$i',
            'title': 'Situation $i',
            'prompt': 'Réponds au scénario',
            'readings': <Json>[],
            if (i == 0) 'oxygenPercent': 28,
            'unit': i < 3 ? 'nombre' : '',
            'options': i < 3
                ? <Json>[]
                : [
                    {'id': expected[i], 'label': 'Décision prudente'},
                    {'id': 'wrong', 'label': 'Autre décision'},
                  ],
          },
      ],
    };
  }

  @override
  Future<Json> checkExercise(String game, int version, Json data) async {
    expect(game, 'nitrox-challenge');
    final i = int.parse(data['questionId']);
    answers.add(data['answer']);
    if (failCheck) {
      failCheck = false;
      throw StateError('offline');
    }
    return {
      'correct': data['answer'] == expected[i],
      'expected': expected[i],
      'unit': '',
      'explanation': 'Explication du scénario $i',
    };
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Nitrox numbers, decisions, retry and replay in ${brightness.name}',
      (t) async {
        t.view.physicalSize = const Size(360, 900);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final api = _Api();
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: NitroxPage(clubId: 1, api: api),
          ),
        );
        await t.pumpAndSettle();
        Future<void> tap(String text) async {
          final target = find.text(text);
          if (target.evaluate().isEmpty) {
            await t.scrollUntilVisible(target, 150);
          }
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          await t.tap(target);
          await t.pumpAndSettle();
        }

        await tap('Jeu indisponible · Réessayer');
        expect(find.text('O₂ 28 %  ·  N₂ 72 %'), findsOneWidget);
        for (var i = 0; i < 5; i++) {
          if (i < 3) {
            await t.ensureVisible(find.byType(TextField));
            await t.pumpAndSettle();
            await t.enterText(find.byType(TextField), _Api.expected[i]);
          } else {
            await tap(i == 4 ? 'Autre décision' : 'Décision prudente');
          }
          await tap('Vérifier ma réponse');
          if (i == 0) {
            expect(
              find.textContaining('Vérification indisponible'),
              findsOneWidget,
            );
            await tap('Vérifier ma réponse');
            expect(api.answers[0], api.answers[1]);
          }
          expect(find.text('Explication du scénario $i'), findsOneWidget);
          await tap(i == 4 ? 'Voir mon bilan' : 'Étape suivante');
        }
        expect(find.text('4 / 5 réponses justes'), findsOneWidget);
        await tap('Rejouer');
        expect(find.text('Étape 1 sur 5'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
