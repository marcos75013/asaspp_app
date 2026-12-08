import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/mission_immersion_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ImmersionApi extends Fake implements AcademyGameApi {
  final submitted = <List<String>>[];
  bool season = false;
  bool failOnce = true;

  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    expect(game, season ? 'season-immersion' : 'mission-immersion');
    expect(version, 1);
    expect(answers['preparationPath'], ['court', 'confirmer']);
    final path = List<String>.from(answers['path']);
    submitted.add(path);
    if (path.isNotEmpty && failOnce) {
      failOnce = false;
      throw StateError('offline');
    }
    return {
      'plan': 'Parcours court',
      'outcome': path.isEmpty ? null : 'REVIEW',
      'scene': path.isEmpty
          ? {
              'title': 'Exploration',
              'event': 'Thomas attend.',
              'depth': 10,
              'minutes': 6,
              'lowestPressure': 150,
              'landmark': 'Proue',
              'heading': 65,
              'options': [
                {'id': 'poursuivre', 'label': 'Continuer la visite'},
              ],
            }
          : null,
      'journal': [
        if (path.isNotEmpty)
          {
            'phase': 'Exploration',
            'decision': 'Continuer la visite',
            'consequence': 'La scène est suspendue.',
            'revision': 'Relire le plan.',
          },
      ],
    };
  }
}

void main() {
  for (final season in [false, true]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'Immersion season=$season, reprise et rejeu en ${brightness.name}',
        (t) async {
          final api = _ImmersionApi()..season = season;
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: MissionImmersionPage(
                api: api,
                season: season,
                preparation: const ['court', 'confirmer'],
                preparationVersion: 1,
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(find.text('Compas · 65°'), findsOneWidget);
          Future<void> tap(String label) async {
            final finder = find.text(label);
            if (finder.evaluate().isEmpty) {
              await t.scrollUntilVisible(finder, 100);
            }
            await t.ensureVisible(finder);
            await t.pumpAndSettle();
            await t.tap(finder);
            await t.pumpAndSettle();
          }

          await tap('Continuer la visite');
          await tap('Connexion interrompue · Réessayer');
          expect(find.text('Débriefing de la palanquée'), findsOneWidget);
          expect(find.text('La scène est suspendue.'), findsOneWidget);
          expect(find.text('À réviser · Relire le plan.'), findsOneWidget);
          await tap('Rejouer avec ce plan');
          expect(find.text('Thomas attend.'), findsOneWidget);
          expect(api.submitted, [
            [],
            ['poursuivre'],
            ['poursuivre'],
            [],
          ]);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
