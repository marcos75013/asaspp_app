import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/diving_signs_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ'
    'AAAACklEQVR4nGNgAAIAAAUAAen63NgAAAAASUVORK5CYII=';

class _Game extends Fake implements AcademyGameApi {
  Map<String, String>? submitted;
  String? submittedRound;

  final bool includeSeries;

  _Game({this.includeSeries = false});

  @override
  Future<Json> signsBoard() async => {
    'contentVersion': 3,
    'media': {
      'thumb-up': _pixel,
      'thumb-down': _pixel,
      'stop': _pixel,
      'cold': _pixel,
    },
    'previews': [
      {
        'id': 'cold',
        'label': 'J’ai froid',
        'note': 'Le mouvement reste à filmer.',
      },
    ],
    if (includeSeries)
      'rounds': [
        {
          'id': 'board',
          'title': 'Les essentiels',
          'left': [
            {'id': 'thumb-up', 'label': 'Pouce vers le haut'},
          ],
          'right': [
            {'id': 'a', 'label': 'On remonte'},
          ],
        },
        {
          'id': 'arret-et-pression',
          'title': 'Arrêt et pression',
          'left': [
            {'id': 'stop', 'label': 'Paume ouverte, doigts vers le haut'},
            {'id': 'end_dive', 'label': 'Avant-bras croisés en X'},
          ],
          'right': [
            {'id': 'a', 'label': 'Fin de plongée'},
            {'id': 'b', 'label': 'Stop / Attends'},
          ],
        },
      ],
    'left': [
      {'id': 'thumb-up', 'label': 'Pouce vers le haut'},
      {'id': 'thumb-down', 'label': 'Pouce vers le bas'},
    ],
    'right': [
      {'id': 'a', 'label': 'On descend'},
      {'id': 'b', 'label': 'On remonte'},
    ],
  };

  @override
  Future<Json> checkSigns(
    int version,
    Map<String, String> links, {
    String? roundId,
  }) async {
    submitted = links;
    submittedRound = roundId;
    if (roundId == 'arret-et-pression') {
      return {
        'score': 0,
        'total': 2,
        'explanations': {'stop': 'La paume indique de s’arrêter.'},
        'pairs': [
          {'leftId': 'stop', 'expectedRightId': 'b', 'correct': false},
          {'leftId': 'end_dive', 'expectedRightId': 'a', 'correct': false},
        ],
      };
    }
    return {
      'score': 2,
      'total': 2,
      'pairs': [
        {'leftId': 'thumb-up', 'expectedRightId': 'b', 'correct': true},
        {'leftId': 'thumb-down', 'expectedRightId': 'a', 'correct': true},
      ],
    };
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Déplacer un lien, vérifier et rejouer en ${brightness.name}', (
      tester,
    ) async {
      final api = _Game();
      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: DivingSignsPage(clubId: 1, api: api),
        ),
      );
      await tester.pumpAndSettle();
      final zoom = find.byTooltip('Agrandir le geste : Pouce vers le haut');
      await tester.ensureVisible(zoom);
      await tester.tap(zoom);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Fermer'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('0 / 2 liens tracés'), -65);
      expect(find.text('0 / 2 liens tracés'), findsOneWidget);
      final verify = find.widgetWithText(FilledButton, 'Vérifier les liens');
      expect(tester.widget<FilledButton>(verify).onPressed, isNull);
      for (final label in [
        'Pouce vers le haut',
        'On descend',
        'Pouce vers le bas',
        'On descend',
        'Pouce vers le haut',
        'On remonte',
        'Vérifier les liens',
      ]) {
        final item = find.text(label);
        await tester.ensureVisible(item);
        await tester.tap(item);
        await tester.pumpAndSettle();
      }
      expect(api.submitted, {'thumb-up': 'b', 'thumb-down': 'a'});
      await tester.scrollUntilVisible(find.text('2 / 2 liens corrects'), -65);
      expect(find.text('2 / 2 liens corrects'), findsOneWidget);
      await tester.ensureVisible(find.text('Rejouer'));
      await tester.tap(find.text('Rejouer'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('0 / 2 liens tracés'), -65);
      expect(find.text('0 / 2 liens tracés'), findsOneWidget);
      final previews = find.text('Aperçus des gestes à filmer');
      await tester.scrollUntilVisible(previews, 75);
      await tester.tap(previews);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('J’ai froid'), 75);
      expect(find.text('Le mouvement reste à filmer.'), findsOneWidget);
      expect(tester.widget<FilledButton>(verify).onPressed, isNull);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Une révision cible sa série, même avec texte agrandi', (
    tester,
  ) async {
    final api = _Game(includeSeries: true);
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(1.5),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: DivingSignsPage(
          clubId: 1,
          exerciseId: 'arret-et-pression',
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Arrêt et pression'), 80);
    expect(find.text('Arrêt et pression'), findsOneWidget);
    expect(find.text('Les essentiels'), findsNothing);
    for (final label in [
      'Paume ouverte, doigts vers le haut',
      'Fin de plongée',
      'Avant-bras croisés en X',
      'Stop / Attends',
      'Vérifier les liens',
    ]) {
      final item = find.text(label);
      await tester.scrollUntilVisible(item.hitTestable(), 65);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }
    expect(api.submittedRound, 'arret-et-pression');
    expect(api.submitted, {'stop': 'a', 'end_dive': 'b'});
    await tester.scrollUntilVisible(find.text('0 / 2 liens corrects'), -80);
    expect(find.text('0 / 2 liens corrects'), findsOneWidget);
    final explanation = find.textContaining('La paume indique de s’arrêter.');
    await tester.scrollUntilVisible(explanation, 80);
    expect(explanation, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
