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
  @override
  Future<List<Json>> reviews() async {
    loads++;
    if (pending != null) return pending!.future;
    if (loads == 1) throw StateError('offline');
    return [
      {
        'gameId': 'laboratoire-physique',
        'exerciseId': 'boyle',
        'title': 'Les lois physiques',
        'prompt': 'Retrouve le volume du gaz.',
        'dueAt': '2026-12-01T10:00:00Z',
        'active': true,
        'due': true,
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
      expect(t.takeException(), isNull);
    });
  }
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
