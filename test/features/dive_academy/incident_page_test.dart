import 'dart:async';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/incident_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Json scene(String clue, String a, String b) => {
  'clue': clue,
  'options': [
    for (final id in [a, b]) {'id': id, 'label': id},
  ],
};

class _Api extends Fake implements AcademyGameApi {
  bool offline = true;
  Completer<Json>? pending;
  final paths = <List<String>>[];
  @override
  Future<Json> exerciseBoard(String id) async => {
    'schemaVersion': 1,
    'contentVersion': 1,
    'scenarios': [
      {
        'id': 'dossier',
        'title': 'Le signal',
        'opening': scene('Premier indice', 'Pause', 'Continuer'),
      },
    ],
  };
  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    expect(game, 'detective-des-incidents');
    expect(version, 1);
    expect(answers['scenarioId'], 'dossier');
    final path = List<String>.from(answers['path']);
    paths.add(path);
    if (pending != null) return pending!.future;
    if (offline) {
      offline = false;
      throw StateError('offline');
    }
    return {
      'scene': path.length == 1
          ? scene('Indice après ${path.first}', 'Transmettre', 'Supposer')
          : null,
      'decisions': [
        for (final id in path)
          {
            'choice': id,
            'prudent': id != 'Continuer',
            'explanation': 'Retour sur $id',
          },
      ],
    };
  }
}

Future<void> tap(WidgetTester t, String label) async {
  final target = find.text(label);
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Branches, retry, debrief and replay in ${brightness.name}', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final api = _Api();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: IncidentPage(clubId: 1, api: api),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Le signal');
      await tap(t, 'Pause');
      await tap(t, 'Choisir cette décision');
      expect(find.textContaining('Ta décision est conservée'), findsOneWidget);
      await tap(t, 'Choisir cette décision');
      expect(api.paths[0], api.paths[1]);
      expect(find.text('Indice après Pause'), findsOneWidget);
      await tap(t, 'Transmettre');
      await tap(t, 'Choisir cette décision');
      expect(api.paths.last, ['Pause', 'Transmettre']);
      expect(find.text('Débrief de l’enquête'), findsOneWidget);
      expect(find.text('Retour sur Transmettre'), findsOneWidget);
      await tap(t, 'Explorer une autre branche');
      await tap(t, 'Continuer');
      await tap(t, 'Choisir cette décision');
      expect(find.text('Indice après Continuer'), findsOneWidget);
      await tap(t, 'Tous les dossiers');
      expect(find.text('Carnet d’enquête'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('Club change discards pending investigation', (t) async {
    final api = _Api()..pending = Completer<Json>();
    await t.pumpWidget(MaterialApp(home: IncidentPage(clubId: 1, api: api)));
    await t.pumpAndSettle();
    await tap(t, 'Le signal');
    await tap(t, 'Pause');
    await t.ensureVisible(find.text('Choisir cette décision'));
    await t.tap(find.text('Choisir cette décision'));
    await t.pump();
    SharedPreferences.setMockInitialValues({'active_association_id': 1});
    await AuthStorage().saveActiveAssociationId(2);
    api.pending!.complete({});
    await t.pumpAndSettle();
    expect(find.textContaining('Le club actif a changé'), findsOneWidget);
    expect(find.text('Premier indice'), findsNothing);
  });
}
