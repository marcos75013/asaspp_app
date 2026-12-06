import 'dart:async';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/breathing_animation.dart';
import 'package:asaspp_app/features/dive_academy/presentation/buoyancy_scene.dart';
import 'package:asaspp_app/features/dive_academy/presentation/lung_ballast_page.dart';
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
    expect(id, 'poumon-ballast');
    if (failLoad) {
      failLoad = false;
      throw StateError('offline');
    }
    return {
      'contentVersion': 1,
      'questions': [
        for (final id in ['inspiration', 'expiration', 'remontee'])
          {
            'id': id,
            'prompt': 'Observe $id',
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
    expect(game, 'poumon-ballast');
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
        child: LungBallastPage(clubId: 1, api: api),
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
          await _tap(
            tester,
            i == 1 ? 'Autre proposition' : 'Respiration normale',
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
          await _tap(tester, i == 2 ? 'Voir mon bilan' : 'Continuer');
        }
        expect(find.text('2 / 3 réponses justes'), findsOneWidget);
        await _tap(tester, 'Comprendre le poumon ballast');
        expect(
          find.textContaining('Le volume pulmonaire augmente'),
          findsOneWidget,
        );
        await _tap(tester, 'Rejouer');
        await tester.scrollUntilVisible(find.text('Question 1 sur 3'), 120);
        expect(find.text('Question 1 sur 3'), findsOneWidget);
        expect(find.text('Bonne réponse'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'animation runs, pauses, supports still phases and stops in the background',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: BreathingAnimation())),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final initial = tester
          .widget<BuoyancyScene>(find.byType(BuoyancyScene))
          .lungFraction!;
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.widget<BuoyancyScene>(find.byType(BuoyancyScene)).lungFraction!,
        greaterThan(initial),
      );
      expect(
        tester.widget<BuoyancyScene>(find.byType(BuoyancyScene)).volume,
        4,
      );
      await tester.tap(find.text('Pause de l’animation'));
      await tester.pumpAndSettle();
      final paused = tester
          .widget<BuoyancyScene>(find.byType(BuoyancyScene))
          .lungFraction;
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.widget<BuoyancyScene>(find.byType(BuoyancyScene)).lungFraction,
        paused,
      );
      await tester.tap(find.text('Voir l’inspiration'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<BuoyancyScene>(find.byType(BuoyancyScene)).lungFraction,
        1,
      );
      await tester.tap(find.text('Voir l’expiration'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<BuoyancyScene>(find.byType(BuoyancyScene)).lungFraction,
        0,
      );
      await tester.tap(find.text('Relancer l’animation'));
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 1));
      final background = tester
          .widget<BuoyancyScene>(find.byType(BuoyancyScene))
          .lungFraction;
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.widget<BuoyancyScene>(find.byType(BuoyancyScene)).lungFraction,
        background,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'reduced motion presents static phases without automatic animation',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: BreathingAnimation()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pause de l’animation'), findsNothing);
      final scene = tester.widget<BuoyancyScene>(find.byType(BuoyancyScene));
      await tester.pump(const Duration(seconds: 2));
      expect(
        tester.widget<BuoyancyScene>(find.byType(BuoyancyScene)).lungFraction,
        scene.lungFraction,
      );
      await tester.tap(find.text('Voir l’inspiration'));
      await tester.pumpAndSettle();
      expect(find.text('Inspiration · arrêt sur image'), findsOneWidget);
    },
  );

  testWidgets('club changes invalidate an in-flight answer', (tester) async {
    final api = _Api()..pending = Completer<Json>();
    await _open(tester, Brightness.light, api);
    await _tap(tester, 'Respiration normale');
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
