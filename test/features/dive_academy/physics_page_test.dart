import 'dart:async';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/physics_experiment.dart';
import 'package:asaspp_app/features/dive_academy/presentation/physics_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends Fake implements AcademyGameApi {
  bool failLoad = false;
  bool failCheck = true;
  Completer<Json>? pending;
  final submissions = <Json>[];
  @override
  Future<Json> exerciseBoard(String id) async {
    expect(id, 'laboratoire-physique');
    if (failLoad) {
      failLoad = false;
      throw StateError('offline');
    }
    return {
      'contentVersion': 1,
      'questions': [
        for (final id in ['boyle', 'archimedes', 'dalton', 'henry'])
          {
            'id': id,
            'prompt': 'Observe $id',
            'options': [
              {'id': 'correct', 'label': 'Bonne observation'},
              {'id': 'incorrect', 'label': 'Autre proposition'},
            ],
          },
      ],
    };
  }

  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    expect(game, 'laboratoire-physique');
    expect(version, 1);
    submissions.add(Map.of(answers));
    if (pending != null) return pending!.future;
    if (failCheck) {
      failCheck = false;
      throw StateError('offline');
    }
    return {
      'correct': answers['choice'] == 'correct',
      'explanation': 'Observe le volume et respire normalement.',
    };
  }
}

Future<void> _open(WidgetTester tester, Brightness brightness, _Api api) async {
  tester.view.physicalSize = const Size(320, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: PhysicsPage(clubId: 1, api: api),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 120);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'load retry, answer retry, correction, score and replay in ${brightness.name}',
      (tester) async {
        final api = _Api()..failLoad = true;
        await _open(tester, brightness, api);
        await _tap(tester, 'Jeu indisponible · Réessayer');
        for (var i = 0; i < 4; i++) {
          await _tap(
            tester,
            i == 1 ? 'Autre proposition' : 'Bonne observation',
          );
          await _tap(tester, 'Vérifier');
          if (i == 0) {
            expect(
              find.textContaining('Ta sélection est conservée'),
              findsOneWidget,
            );
            await _tap(tester, 'Vérifier');
            expect(api.submissions[0], api.submissions[1]);
          }
          expect(
            find.text(i == 1 ? 'À revoir' : 'Bonne réponse'),
            findsOneWidget,
          );
          await _tap(tester, i == 3 ? 'Voir mon bilan' : 'Continuer');
        }
        expect(find.text('3 / 4 réponses justes'), findsOneWidget);
        await _tap(tester, 'Rejouer');
        await tester.scrollUntilVisible(find.text('Question 1 sur 4'), 120);
        expect(find.text('Question 1 sur 4'), findsOneWidget);
        expect(find.text('Bonne réponse'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('reference values, ratios, monotonicity and invalid model inputs', () {
    expect(PhysicsReading.result('boyle', 2), 3);
    expect(PhysicsReading.result('archimedes', 2), 20);
    expect(PhysicsReading.result('dalton', 4), closeTo(.84, 1e-10));
    expect(PhysicsReading.result('henry', 2), 2);
    for (final kind in ['boyle', 'archimedes', 'dalton', 'henry']) {
      for (var i = 10; i <= 40; i++) {
        final p = i / 10;
        final r = PhysicsReading.result(kind, p);
        expect(r, isPositive);
        expect(
          kind == 'boyle' ? r * p : r / p,
          closeTo(PhysicsReading.result(kind, 1), 1e-9),
        );
      }
      for (final v in [0.0, 4.1, double.nan, double.infinity]) {
        expect(() => PhysicsReading.result(kind, v), throwsArgumentError);
      }
    }
    expect(() => PhysicsReading.result('unknown', 1), throwsArgumentError);
  });
  for (final kind in ['boyle', 'archimedes', 'dalton', 'henry']) {
    testWidgets('manipulate and reset $kind', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PhysicsExperiment(kind: kind)),
        ),
      );
      await tester.pumpAndSettle();
      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChanged!(4);
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 4);
      await tester.tap(find.text('Réinitialiser'));
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
    });
  }

  testWidgets('club changes invalidate an in-flight answer', (tester) async {
    final api = _Api()..pending = Completer<Json>();
    await _open(tester, Brightness.light, api);
    await _tap(tester, 'Bonne observation');
    await tester.ensureVisible(find.text('Vérifier'));
    await tester.tap(find.text('Vérifier'));
    await tester.pump();
    SharedPreferences.setMockInitialValues({'active_association_id': 1});
    await AuthStorage().saveActiveAssociationId(2);
    api.pending!.complete({'correct': true, 'explanation': 'Late result'});
    await tester.pumpAndSettle();
    expect(find.textContaining('Le club actif a changé'), findsOneWidget);
    expect(find.text('Bonne réponse'), findsNothing);
  });
}
