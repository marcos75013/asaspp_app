import 'dart:async';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/orientation_page.dart';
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
    expect(id, 'mission-orientation');
    if (failLoad) {
      failLoad = false;
      throw StateError('offline');
    }
    return {
      'contentVersion': 1,
      'context': 'Carte fictive sans courant',
      'points': [
        {'id': 'a', 'label': 'Mouillage', 'x': 20, 'y': 20},
        {'id': 'b', 'label': 'Récif', 'x': 80, 'y': 20},
        {'id': 'c', 'label': 'Épave', 'x': 20, 'y': 80},
      ],
      'questions': [
        for (final id in ['outbound', 'crossing', 'return'])
          {
            'id': id,
            'prompt': 'Observe $id',
            'from': 'a',
            'to': 'b',
            'options': [
              {'id': 'correct', 'label': 'Respiration normale'},
              {'id': 'incorrect', 'label': 'Autre proposition'},
            ],
          },
      ],
    };
  }

  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    expect(game, 'mission-orientation');
    expect(version, 1);
    submissions.add(Map.of(answers));
    if (pending != null) return pending!.future;
    if (failCheck) {
      failCheck = false;
      throw StateError('offline');
    }
    return {
      'correct': answers['heading'] == 90,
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
        child: OrientationPage(clubId: 1, api: api),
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
        for (var i = 0; i < 3; i++) {
          await _tap(tester, i == 1 ? 'Sud' : 'Est');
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
          await _tap(tester, i == 2 ? 'Voir mon bilan' : 'Continuer');
        }
        expect(find.text('2 / 3 réponses justes'), findsOneWidget);
        await _tap(tester, 'Rejouer');
        await tester.scrollUntilVisible(find.text('Question 1 sur 3'), 120);
        expect(find.text('Question 1 sur 3'), findsOneWidget);
        expect(find.text('Bonne réponse'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('heading controls wrap and slider submits the selected degree', (
    tester,
  ) async {
    final api = _Api()..failCheck = false;
    await _open(tester, Brightness.dark, api);
    await _tap(tester, '−5°');
    expect(find.text('Cap choisi : 355°'), findsOneWidget);
    await _tap(tester, '+5°');
    expect(find.text('Cap choisi : 0°'), findsOneWidget);
    final slider = find.byType(Slider);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final widget = tester.widget<Slider>(slider);
    widget.onChanged!(225);
    await tester.pumpAndSettle();
    expect(find.text('Cap choisi : 225°'), findsOneWidget);
    await _tap(tester, 'Vérifier');
    expect(api.submissions.last['heading'], 225);
  });

  testWidgets('club changes invalidate an in-flight answer', (tester) async {
    final api = _Api()..pending = Completer<Json>();
    await _open(tester, Brightness.light, api);
    await _tap(tester, 'Est');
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
