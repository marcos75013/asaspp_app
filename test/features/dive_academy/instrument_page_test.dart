import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/instrument_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends Fake implements AcademyGameApi {
  _Api(this.game, {this.workshopAvailable = false});
  final InstrumentGame game;
  final bool workshopAvailable;
  bool offline = true;
  @override
  Future<Json> exerciseBoard(String id) async {
    expect(id, game.id);
    return {
      'contentVersion': 2,
      'workshopAvailable': workshopAvailable,
      'rounds': [
        {
          'id': 'test',
          'prompt': 'Lis les indications.',
          if (game == InstrumentGame.computer)
            'theme': {
              'title': 'Pendant la remontée',
              'explanation':
                  'Les deux durées ont des significations différentes.',
            },
          'tiles': [
            {'id': 'one', 'label': 'TIME', 'value': '2 min'},
            {'id': 'two', 'label': 'TTS', 'value': '7 min'},
          ],
          'options': [
            {'id': 'one', 'label': '2 min au total'},
            {'id': 'two', 'label': '7 min au total'},
          ],
        },
      ],
    };
  }

  @override
  Future<Json> checkExercise(String gameId, int version, Json answers) async {
    expect(gameId, game.id);
    expect(version, 2);
    expect(answers['roundId'], 'test');
    if (offline) {
      offline = false;
      throw Exception('offline');
    }
    return {
      'correct': answers['choice'] == 'two',
      if (game == InstrumentGame.computer) 'correctZone': 'two',
      'explanation': 'Correction de la situation.',
    };
  }
}

void main() {
  testWidgets('ouvre l’atelier uniquement si le plateau l’autorise', (
    tester,
  ) async {
    const game = InstrumentGame.dtr;
    Future<void> open(bool allowed) async {
      await tester.pumpWidget(
        MaterialApp(
          home: InstrumentPage(
            key: ValueKey(allowed),
            game: game,
            clubId: 1,
            api: _Api(game, workshopAvailable: allowed),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final workshop = find.text('Ouvrir l’atelier DTR');
    await open(false);
    expect(workshop, findsNothing);
    await open(true);
    await tester.scrollUntilVisible(workshop.hitTestable(), 100);
    await tester.tap(workshop);
    await tester.pumpAndSettle();
    expect(find.text('Atelier Mission DTR'), findsOneWidget);
  });

  for (final theme in Brightness.values) {
    for (final game in InstrumentGame.values) {
      testWidgets('${game.name} retry, score and replay in ${theme.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: theme),
            home: InstrumentPage(game: game, clubId: 1, api: _Api(game)),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String label) async {
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        if (game == InstrumentGame.computer) {
          expect(
            tester.getTopLeft(find.text('Pendant la remontée')).dy,
            greaterThanOrEqualTo(
              tester
                      .getBottomLeft(
                        find.widgetWithText(FilledButton, 'Vérifier'),
                      )
                      .dy +
                  10,
            ),
          );
          await tap('Pendant la remontée');
          expect(
            find.text('Les deux durées ont des significations différentes.'),
            findsOneWidget,
          );
          await tap('Pendant la remontée');
        }
        await tap(game == InstrumentGame.dtr ? '7 min au total' : 'TTS');
        await tap('Vérifier');
        expect(
          find.textContaining('Vérification indisponible'),
          findsOneWidget,
        );
        await tap('Vérifier');
        expect(find.text('Bonne réponse'), findsOneWidget);
        await tap('Voir mon bilan');
        expect(find.text('1 / 1 réponses justes'), findsOneWidget);
        await tap('Rejouer');
        await tap(game == InstrumentGame.dtr ? '2 min au total' : 'TIME');
        await tap('Vérifier');
        expect(find.text('À revoir'), findsOneWidget);
        if (game == InstrumentGame.computer) {
          expect(find.bySemanticsLabel(RegExp('Bonne zone')), findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp('Zone choisie, incorrecte')),
            findsOneWidget,
          );
        }
        await tap('Voir mon bilan');
        expect(find.text('0 / 1 réponses justes'), findsOneWidget);
      });
    }
  }
}
