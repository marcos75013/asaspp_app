import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/dive_profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends Fake implements AcademyGameApi {
  bool offline = true;
  Json? submitted;
  String? submittedScenario;
  Json _scenario(String id, String name) => {
    'scenarioId': id,
    'name': name,
    'contentVersion': 1,
    'title': 'Construis le profil',
    'endTime': 26,
    'depths': [0, 6, 12, 18, 24],
    'instructions': ['Un profil fictif'],
    'points': [
      for (final (id, label, t, d, min, max) in [
        ('descente', 'Fin de descente', 3, 18, 3, 5),
        ('exploration', 'Fin d’exploration', 15, 24, 13, 16),
        ('palier-debut', 'Début du palier', 21, 6, 20, 21),
        ('palier-fin', 'Fin du palier', 23, 12, 23, 24),
      ])
        {
          'id': id,
          'label': label,
          'minTime': min,
          'maxTime': max,
          'initial': {'time': t, 'depth': d},
        },
    ],
  };
  @override
  Future<Json> exerciseBoard(String id) async => {
    'contentVersion': 2,
    'title': 'Construis le profil',
    'points': _scenario('board', 'Profil initial')['points'],
    'scenarios': [
      _scenario('board', 'Profil initial'),
      _scenario('second', 'Deuxième profil'),
    ],
  };
  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    expect(game, 'profil-de-plongee');
    expect(version, 2);
    submittedScenario = answers['scenarioId'];
    submitted = {
      for (final e in (answers['positions'] as Json).entries)
        e.key: Map<String, dynamic>.from(e.value),
    };
    if (offline) {
      offline = false;
      throw Exception('network');
    }
    return {
      'score': 3,
      'total': 5,
      'example': submitted,
      'checks': [
        {
          'correct': false,
          'label': 'Palier',
          'explanation': 'Observe la durée.',
        },
      ],
    };
  }
}

void main() {
  for (final theme in Brightness.values) {
    testWidgets(
      'profile drag, accessible controls, retry and reset in ${theme.name}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = _Api();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: theme),
            home: DiveProfilePage(clubId: 1, api: api),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Fin d’exploration'));
        await tester.tap(find.text('Fin d’exploration'));
        await tester.pumpAndSettle();
        final graphPoint = find.byWidgetPredicate(
          (w) =>
              w is Semantics && w.properties.label == 'Point Fin d’exploration',
        );
        await tester.ensureVisible(graphPoint);
        final gesture = await tester.startGesture(tester.getCenter(graphPoint));
        await tester.pump(const Duration(milliseconds: 600));
        await gesture.moveBy(const Offset(0, -50));
        await gesture.up();
        await tester.pumpAndSettle();
        final depths = find.byType(Slider).last;
        expect(tester.widget<Slider>(depths).value, 3);
        await tester.ensureVisible(depths);
        tester.widget<Slider>(depths).onChanged!(2);
        await tester.pumpAndSettle();
        expect(find.textContaining('12 m'), findsWidgets);
        Future<void> tap(String label) async {
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tap('Vérifier le profil');
        expect(
          find.textContaining('Tes points sont conservés'),
          findsOneWidget,
        );
        await tap('Vérifier le profil');
        expect(api.submitted!['exploration']['depth'], 12);
        expect(api.submittedScenario, 'board');
        expect(find.text('3 / 5 contraintes respectées'), findsOneWidget);
        await tap('Superposer un exemple corrigé');
        expect(find.textContaining('Tirets · exemple corrigé'), findsOneWidget);
        await tap('Ajuster mes points');
        expect(tester.widget<Slider>(find.byType(Slider).last).value, 2);
        await tap('Vérifier le profil');
        await tap('Recommencer');
        expect(tester.widget<Slider>(find.byType(Slider).last).value, 3);
        await tap('Vérifier le profil');
        await tap('Scénario suivant');
        expect(find.text('Scénario 2 sur 2'), findsOneWidget);
        await tap('Vérifier le profil');
        expect(api.submittedScenario, 'second');
        expect(tester.takeException(), isNull);
      },
    );
  }
}
