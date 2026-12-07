import 'dart:async';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/academy_reviews_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReviewApi extends Fake implements AcademyGameApi {
  Completer<List<Json>>? pending;
  int loads = 0;
  bool incident = false;

  @override
  Future<void> startReview(String game, String exercise) async {
    expect(
      (game, exercise),
      incident
          ? ('detective-des-incidents', 'second')
          : ('laboratoire-physique', 'boyle'),
    );
  }

  @override
  Future<Json> exerciseBoard(String game) async {
    if (incident) {
      return {
        'schemaVersion': 1,
        'contentVersion': 1,
        'scenarios': [
          {
            'id': 'first',
            'title': 'Premier dossier',
            'opening': {'clue': 'Premier indice', 'options': <Json>[]},
          },
          {
            'id': 'second',
            'title': 'Deuxième dossier',
            'opening': {'clue': 'Deuxième indice', 'options': <Json>[]},
          },
        ],
      };
    }
    return {
      'contentVersion': 1,
      'questions': [
        {'id': 'henry', 'prompt': 'Première question', 'options': <Json>[]},
        {'id': 'boyle', 'prompt': 'Deuxième question', 'options': <Json>[]},
      ],
    };
  }

  bool active = true;
  bool due = true;

  @override
  Future<void> pauseReview(String game, String exercise) async {
    expect(game, 'laboratoire-physique');
    expect(exercise, 'boyle');
    active = false;
  }

  @override
  Future<List<Json>> reviews() async {
    loads++;
    if (pending != null) return pending!.future;
    if (loads == 1) throw StateError('offline');
    return [
      {
        'gameId': incident ? 'detective-des-incidents' : 'laboratoire-physique',
        'exerciseId': incident ? 'second' : 'boyle',
        'title': incident ? 'Détective des incidents' : 'Les lois physiques',
        'prompt': 'Retrouve le volume du gaz.',
        'dueAt': '2026-12-01T10:00:00Z',
        'active': active,
        'due': due,
        'stage': 0,
      },
    ];
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Retry and saved review appear in ${brightness.name}', (
      t,
    ) async {
      final api = ReviewApi();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: AcademyReviewsPage(clubId: 1, api: api),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Révisions indisponibles · Réessayer'));
      await t.pumpAndSettle();
      expect(find.text('Les lois physiques'), findsOneWidget);
      expect(find.textContaining('En cours'), findsOneWidget);
      expect(
        find.textContaining('Ta révision en cours est conservée'),
        findsOneWidget,
      );
      await t.tap(find.byTooltip('Remettre cette révision en attente'));
      await t.pumpAndSettle();
      expect(find.textContaining('À revoir'), findsOneWidget);
      expect(find.textContaining('En cours'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
  for (final incident in [false, true]) {
    testWidgets(
      incident ? 'Opens the selected case' : 'Opens the selected question',
      (t) async {
        final api = ReviewApi()
          ..loads = 1
          ..incident = incident;
        await t.pumpWidget(
          MaterialApp(home: AcademyReviewsPage(clubId: 1, api: api)),
        );
        await t.pumpAndSettle();
        await t.tap(
          find.text(
            incident ? 'Détective des incidents' : 'Les lois physiques',
          ),
        );
        await t.pumpAndSettle();
        if (!incident) {
          await t.scrollUntilVisible(find.text('Deuxième question'), 180);
        }
        expect(
          find.text(incident ? 'Deuxième indice' : 'Deuxième question'),
          findsOneWidget,
        );
        expect(
          find.text(incident ? 'Premier indice' : 'Première question'),
          findsNothing,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('A future review has a date and no start button', (t) async {
    final api = ReviewApi()
      ..loads = 1
      ..active = false
      ..due = false;
    await t.pumpWidget(
      MaterialApp(home: AcademyReviewsPage(clubId: 1, api: api)),
    );
    await t.pumpAndSettle();
    expect(find.text('Tu es à jour'), findsOneWidget);
    expect(find.text('Prévue le 01/12/2026'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Réviser'), findsNothing);
  });
  testWidgets('A late review from another club is ignored', (t) async {
    SharedPreferences.setMockInitialValues({'active_association_id': 1});
    final api = ReviewApi()..pending = Completer<List<Json>>();
    await t.pumpWidget(
      MaterialApp(home: AcademyReviewsPage(clubId: 1, api: api)),
    );
    await t.pump();
    await AuthStorage().saveActiveAssociationId(2);
    api.pending!.complete([]);
    await t.pumpAndSettle();
    expect(find.textContaining('Le club actif a changé'), findsOneWidget);
    expect(find.textContaining('Tes premières révisions'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
