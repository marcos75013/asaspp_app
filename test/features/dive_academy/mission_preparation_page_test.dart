import 'dart:async';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/mission_preparation_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Json scene(int step) => {
  'step': step,
  'title': 'Étape $step',
  'speaker': 'Sophie · N3',
  'clue': 'Scène fictive $step',
  'options': [
    {'id': 'choix', 'label': 'Décision adaptée'},
    {'id': 'reporter', 'label': 'Reporter la plongée avec le DP'},
  ],
};

class _Api extends Fake implements AcademyGameApi {
  bool season = false;
  bool offline = false, boardOffline = false;
  Completer<Json>? pending;
  final paths = <List<String>>[];
  @override
  Future<Json> exerciseBoard(String id) async {
    expect(id, season ? 'season-preparation' : 'mission-preparation');
    if (boardOffline) {
      boardOffline = false;
      throw StateError('offline');
    }
    return {
      'schemaVersion': 1,
      'contentVersion': 1,
      'title': season ? 'Première plongée de saison' : 'L’épave mystérieuse',
      'context': 'Données fictives',
      'instructions': ['Limites du DP'],
      'crew': [
        {'name': 'Sophie', 'level': 'N3', 'recentDive': 'Il y a 7 mois'},
      ],
      'opening': scene(1),
      'source': {
        'title': 'Source officielle',
        'url': 'https://ffessm.fr',
        'version': 'Décembre 2025',
      },
    };
  }

  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    if (game == (season ? 'season-immersion' : 'mission-immersion')) {
      expect(version, 1);
      expect(answers['preparationVersion'], 1);
      expect(answers['preparationPath'], List.filled(6, 'choix'));
      return {
        'plan': 'Plan abrité',
        'journal': [],
        'scene': {
          'title': 'Descente au mouillage',
          'depth': 4,
          'minutes': 2,
          'lowestPressure': 190,
          'landmark': 'Au mouillage',
          'options': [],
          'event': 'Le groupe est réuni.',
        },
      };
    }
    expect(game, season ? 'season-preparation' : 'mission-preparation');
    expect(version, 1);
    final path = List<String>.from(answers['path']);
    paths.add(path);
    if (pending != null) return pending!.future;
    if (offline) {
      offline = false;
      throw StateError('offline');
    }
    final end = path.last == 'reporter' || path.length == 6;
    return {
      'scene': end ? null : scene(path.length + 1),
      'decisions': [
        for (final id in path)
          {'choice': id, 'prudent': true, 'explanation': 'Conséquence de $id'},
      ],
      'outcome': end
          ? (path.last == 'reporter' ? 'POSTPONED' : 'PREPARED')
          : null,
      'plan': path.length >= 5 ? 'Plan abrité' : null,
    };
  }
}

Future<void> tap(WidgetTester t, String label) async {
  final target = find.text(label);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      250,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  for (final variant in [false, true]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'Mission season=$variant preparation, retry, report and replay in ${brightness.name}',
        (t) async {
          t.view.physicalSize = const Size(360, 800);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          final api = _Api()
            ..season = variant
            ..offline = true;
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: MissionPreparationPage(
                clubId: 1,
                api: api,
                season: variant,
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(
            find.text(
              variant ? 'Première plongée de saison' : 'L’épave mystérieuse',
            ),
            findsOneWidget,
          );
          await tap(t, 'Décision adaptée');
          await tap(t, 'Confirmer ma décision');
          expect(
            find.textContaining('Ta décision est conservée'),
            findsOneWidget,
          );
          await tap(t, 'Confirmer ma décision');
          expect(api.paths[0], api.paths[1]);
          for (var i = 2; i <= 6; i++) {
            expect(find.text('Étape $i'), findsOneWidget);
            await tap(t, 'Décision adaptée');
            await tap(t, 'Confirmer ma décision');
          }
          expect(find.text('Préparation partagée'), findsOneWidget);
          await tap(t, 'Plan retenu');
          expect(find.text('Plan abrité'), findsOneWidget);
          await tap(t, 'Commencer l’immersion');
          expect(find.text('Descente au mouillage'), findsOneWidget);
          await t.tap(find.byTooltip('Retour'));
          await t.pumpAndSettle();
          await tap(t, 'Rejouer la préparation');
          await tap(t, 'Reporter la plongée avec le DP');
          await tap(t, 'Confirmer ma décision');
          expect(api.paths.last, ['reporter']);
          expect(find.text('Un report prudent'), findsOneWidget);
          expect(find.text('Commencer l’immersion'), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
  testWidgets('Board failure can be retried', (t) async {
    final api = _Api()..boardOffline = true;
    await t.pumpWidget(
      MaterialApp(home: MissionPreparationPage(clubId: 1, api: api)),
    );
    await t.pumpAndSettle();
    await tap(t, 'Mission indisponible · Réessayer');
    expect(find.text('L’épave mystérieuse'), findsOneWidget);
  });
  testWidgets('Club change ignores an in-flight response', (t) async {
    final api = _Api()..pending = Completer<Json>();
    await t.pumpWidget(
      MaterialApp(home: MissionPreparationPage(clubId: 1, api: api)),
    );
    await t.pumpAndSettle();
    await tap(t, 'Décision adaptée');
    await t.ensureVisible(find.text('Confirmer ma décision'));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmer ma décision'));
    await t.pump();
    SharedPreferences.setMockInitialValues({'active_association_id': 1});
    await AuthStorage().saveActiveAssociationId(2);
    api.pending!.complete({});
    await t.pumpAndSettle();
    expect(find.textContaining('Le club actif a changé'), findsOneWidget);
    expect(find.text('Étape 1'), findsNothing);
  });
}
