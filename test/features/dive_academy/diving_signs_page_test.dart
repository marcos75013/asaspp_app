import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/diving_signs_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Game extends Fake implements AcademyGameApi {
  Map<String, String>? submitted;

  @override
  Future<Json> signsBoard() async => {
    'contentVersion': 1,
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
  Future<Json> checkSigns(int version, Map<String, String> links) async {
    submitted = links;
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
      expect(find.text('2 / 2 liens corrects'), findsOneWidget);
      await tester.ensureVisible(find.text('Rejouer'));
      await tester.tap(find.text('Rejouer'));
      await tester.pumpAndSettle();
      expect(find.text('0 / 2 liens tracés'), findsOneWidget);
    });
  }
}
