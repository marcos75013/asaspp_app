import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/buoyancy_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Json _state(int stable, {String status = 'RUNNING'}) => {
  'depth': 8.0,
  'volume': 4.0,
  'trend': 'Stable',
  'stableObservations': stable,
  'status': status,
  'message': stable == 3 ? 'Trois observations stables.' : '',
};

class _Api extends Fake implements AcademyGameApi {
  bool offline = true;
  Completer<Json>? pending;
  final submissions = <List<String>>[];
  @override
  Future<Json> exerciseBoard(String game) async => {
    'contentVersion': 1,
    'scenarios': [
      {
        'id': 'equilibre',
        'title': 'Équilibre',
        'context': 'Observe le gilet.',
        'initial': _state(0),
      },
      {
        'id': 'autre',
        'title': 'Autre situation',
        'context': 'Après un déplacement.',
        'initial': _state(0),
      },
    ],
  };
  @override
  Future<Json> checkExercise(String game, int version, Json answers) async {
    expect(game, 'maitrise-ton-gilet');
    expect(version, 1);
    final actions = List<String>.from(answers['actions']);
    submissions.add(actions);
    if (pending != null) return pending!.future;
    if (offline) {
      offline = false;
      throw StateError('offline');
    }
    return _state(
      actions.length,
      status: actions.length == 3 ? 'COMPLETE' : 'RUNNING',
    );
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'buoyancy retry, completion, replay and reduced motion in ${brightness.name}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = _Api();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: BuoyancyPage(clubId: 1, api: api),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AnimatedPositioned>(find.byType(AnimatedPositioned))
              .duration,
          Duration.zero,
        );
        Future<void> tap(String text) async {
          final target = find.text(text);
          await tester.scrollUntilVisible(target, 150);
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tap('Gonfler');
        expect(
          find.textContaining('Ta simulation est conservée'),
          findsOneWidget,
        );
        await tap('Réessayer la commande');
        expect(api.submissions, [
          ['inflate'],
          ['inflate'],
        ]);
        await tap('Observer');
        await tap('Observer');
        expect(find.text('Équilibre trouvé'), findsOneWidget);
        expect(find.text('3 / 3 observations stables'), findsOneWidget);
        await tap('Recommencer cette situation');
        expect(find.text('0 / 3 observations stables'), findsOneWidget);
        await tap('Purger');
        expect(api.submissions.last, ['vent']);
        final picker = find.byType(DropdownButtonFormField<int>);
        await tester.scrollUntilVisible(picker, -150);
        await tester.ensureVisible(picker);
        await tester.pumpAndSettle();
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Autre situation').last);
        await tester.pumpAndSettle();
        expect(find.text('0 / 3 observations stables'), findsOneWidget);
        await tap('Comprendre les réactions du gilet');
        expect(
          find.textContaining('une pression ambiante plus faible'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'an in-flight command locks controls and a club change blocks stale results',
    (tester) async {
      final api = _Api()..pending = Completer<Json>();
      await tester.pumpWidget(
        MaterialApp(home: BuoyancyPage(clubId: 1, api: api)),
      );
      await tester.pumpAndSettle();
      final button = find.text('Gonfler');
      await tester.scrollUntilVisible(button, 150);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Gonfler'),
            )
            .onPressed,
        isNull,
      );
      SharedPreferences.setMockInitialValues({'active_association_id': 1});
      await AuthStorage().saveActiveAssociationId(2);
      await tester.pump();
      api.pending!.complete(_state(3, status: 'COMPLETE'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Le club actif a changé'), findsOneWidget);
      expect(find.text('Équilibre trouvé'), findsNothing);
    },
  );
}
