import 'dart:async';

import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/context/cubit/context_cubit.dart';
import 'package:asaspp_app/features/context/data/models/mobile_context_model.dart';
import 'package:asaspp_app/features/context/data/services/mobile_context_api_service.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/dive_academy_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'shows expandable themes in the authorised club in ${brightness.name}',
      (tester) async {
        final api = _ContextApi();
        await _open(tester, api, associationId: 1, brightness: brightness);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        api.response.complete(_clubs());
        await tester.pumpAndSettle();

        final wordmark = find.text('DIVE Academy', findRichText: true);
        expect(wordmark, findsOneWidget);
        if (const bool.fromEnvironment('ACADEMY_LOCAL_DEMO')) {
          final revisions = find.widgetWithText(Card, 'Mes révisions');
          expect(
            tester.getTopLeft(revisions).dy -
                tester
                    .getBottomLeft(
                      find
                          .ancestor(
                            of: wordmark,
                            matching: find.byType(ClipRRect),
                          )
                          .first,
                    )
                    .dy,
            greaterThanOrEqualTo(16),
          );
          await tester.scrollUntilVisible(find.text('Thèmes à explorer'), 100);
          final topic = find.text('Préparation et matériel');
          await tester.scrollUntilVisible(topic.hitTestable(), 100);
          expect(find.text('Check ton matériel'), findsNothing);
          await tester.tap(topic);
          await tester.pumpAndSettle();
          expect(find.text('Check ton matériel'), findsOneWidget);
        } else {
          expect(find.text('Thèmes à explorer'), findsNothing);
          expect(
            find.text(
              'Le catalogue de ton club apparaîtra ici à son ouverture.',
            ),
            findsOneWidget,
          );
        }
      },
    );
  }

  for (final id in [2, 3]) {
    testWidgets('withholds the Academy on a direct link for club $id', (
      tester,
    ) async {
      final api = _ContextApi();
      await _open(tester, api, associationId: id);
      api.response.complete(_clubs());
      await tester.pumpAndSettle();

      expect(find.text('Thèmes à explorer'), findsNothing);
      expect(
        find.text('Cet espace est indisponible pour ton association.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Retour à l’accueil'));
      await tester.pumpAndSettle();
      expect(find.text('Accueil du club'), findsOneWidget);
    });
  }

  testWidgets('defaults to unavailable if the server does not send the flag', (
    tester,
  ) async {
    final api = _ContextApi();
    await _open(tester, api, associationId: 1);
    api.response.complete(_clubs(includeFlag: false));
    await tester.pumpAndSettle();

    expect(find.text('Thèmes à explorer'), findsNothing);
  });

  testWidgets('offers a retry when context loading fails', (tester) async {
    final api = _ContextApi();
    await _open(tester, api, associationId: 1);
    api.response.completeError(StateError('network'));
    await tester.pumpAndSettle();
    expect(find.text('Impossible de charger ton association.'), findsOneWidget);

    api.response = Completer<MobileContextModel>();
    await tester.tap(find.text('Réessayer'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    api.response.complete(_clubs());
    await tester.pumpAndSettle();
    if (const bool.fromEnvironment('ACADEMY_LOCAL_DEMO')) {
      await tester.scrollUntilVisible(find.text('Thèmes à explorer'), 100);
      expect(find.text('Thèmes à explorer'), findsOneWidget);
    } else {
      expect(
        find.text('Le catalogue de ton club apparaîtra ici à son ouverture.'),
        findsOneWidget,
      );
    }
  });
  if (const bool.fromEnvironment('ACADEMY_LOCAL_DEMO')) {
    testWidgets('lists the preparation but sends immersion through its plan', (
      tester,
    ) async {
      final api = _ContextApi();
      await _open(tester, api, associationId: 1);
      api.response.complete(_clubs());
      await tester.pumpAndSettle();
      final missions = find.text('Missions plongée');
      await tester.scrollUntilVisible(missions.hitTestable(), 100);
      await tester.tap(missions);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Première saison · Préparation'),
        100,
      );
      expect(find.text('Première saison · Préparation'), findsOneWidget);
      expect(find.text('Première saison · Immersion'), findsNothing);
    });
  }
}

Future<void> _open(
  WidgetTester tester,
  _ContextApi api, {
  required int associationId,
  Brightness brightness = Brightness.light,
}) async {
  final router = GoRouter(
    initialLocation: DiveAcademyPage.path,
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('Accueil du club')),
      ),
      GoRoute(
        path: DiveAcademyPage.path,
        builder: (_, _) => BlocProvider(
          create: (_) => ContextCubit(
            contextApiService: api,
            authStorage: _SelectedClub(associationId),
          )..loadContext(),
          child: DiveAcademyPage(catalogueApi: _CatalogueApi()),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: router,
      theme: ThemeData(brightness: brightness),
    ),
  );
}

MobileContextModel _clubs({bool includeFlag = true}) {
  final diving = {
    'id': 1,
    'name': 'Club Démo Plongée',
    if (includeFlag) 'diveAcademyEnabled': true,
  };
  return MobileContextModel.fromJson({
    'user': {'id': 17},
    'activeAssociation': diving,
    'associations': [
      diving,
      {'id': 2, 'name': 'Club Démo Tennis', 'diveAcademyEnabled': false},
      {'id': 3, 'name': 'Club Démo Football', 'diveAcademyEnabled': false},
    ],
  });
}

class _ContextApi extends Fake implements MobileContextApiService {
  Completer<MobileContextModel> response = Completer();

  @override
  Future<MobileContextModel> getContext() => response.future;
}

class _SelectedClub extends Fake implements AuthStorage {
  _SelectedClub(this.id);

  final int id;

  @override
  Future<int?> getActiveAssociationId() async => id;
}

class _CatalogueApi extends Fake implements AcademyGameApi {
  @override
  Future<List<Json>> catalogue() async => [
    {
      'id': 'controle-materiel',
      'title': 'Check ton matériel',
      'levels': 'Tous niveaux',
    },
    {
      'id': 'season-preparation',
      'title': 'Première saison · Préparation',
      'levels': 'N3',
    },
    {
      'id': 'season-immersion',
      'title': 'Première saison · Immersion',
      'levels': 'N3',
      'prerequisiteId': 'season-preparation',
    },
  ];
}
