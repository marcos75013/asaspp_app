import 'dart:async';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/academy_progress_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Json summary(int count) => {
  'schemaVersion': 1,
  'xp': count * 10,
  'completedExercises': count,
  'totalExercises': 4,
  'completedActivities': count == 4 ? 1 : 0,
  'activities': [
    {
      'id': 'laboratoire-physique',
      'title': 'Les lois physiques',
      'completed': count,
      'total': 4,
    },
  ],
  'trophies': [
    {
      'id': 'premiers-pas',
      'title': 'Premiers pas',
      'description': 'Réussir un exercice.',
      'earned': count > 0,
    },
    {
      'id': 'exploration',
      'title': 'Curiosité',
      'description': 'Compléter cinq activités.',
      'earned': false,
    },
    {
      'id': 'prudence',
      'title': 'Esprit de palanquée',
      'description': 'Décider ensemble.',
      'earned': false,
    },
  ],
};

class ProgressApi extends Fake implements AcademyGameApi {
  bool offline = true;
  int count = 0;
  List<String> assigned = [];
  Completer<Json>? pending;
  @override
  Future<Json> progression() async {
    if (pending != null) return pending!.future;
    if (offline) {
      offline = false;
      throw StateError('offline');
    }
    return {...summary(count), 'assignedGameIds': assigned};
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Progression, retry, trophy and refresh in ${brightness.name}',
      (t) async {
        t.view.physicalSize = const Size(360, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final api = ProgressApi();
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: AcademyProgressPage(clubId: 1, api: api),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Progression indisponible · Réessayer'));
        await t.pumpAndSettle();
        expect(find.text('0 XP'), findsOneWidget);
        expect(find.text('Obtenu'), findsNothing);
        expect(find.text('Activités affectées'), findsNothing);
        api.assigned = ['laboratoire-physique'];
        api.count = 1;
        await t.tap(find.byTooltip('Actualiser'));
        await t.pumpAndSettle();
        expect(find.text('10 XP'), findsOneWidget);
        expect(find.text('Ta prochaine étape'), findsOneWidget);
        expect(find.text('Ouvrir l’activité'), findsOneWidget);
        expect(find.text('Activité proposée par ton club.'), findsOneWidget);
        expect(find.text('Les lois physiques'), findsWidgets);
        await t.scrollUntilVisible(
          find.text('Obtenu'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Obtenu'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('Late progress is ignored after changing association', (t) async {
    SharedPreferences.setMockInitialValues({'active_association_id': 1});
    final api = ProgressApi()..pending = Completer<Json>();
    await t.pumpWidget(
      MaterialApp(home: AcademyProgressPage(clubId: 1, api: api)),
    );
    await t.pump();
    await AuthStorage().saveActiveAssociationId(2);
    api.pending!.complete(summary(4));
    await t.pumpAndSettle();
    expect(find.textContaining('Le club actif a changé'), findsOneWidget);
    expect(find.text('40 XP'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
