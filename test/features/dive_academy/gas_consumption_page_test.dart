import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/gas_consumption_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _GasApi extends Fake implements AcademyGameApi {
  bool failNextCheck = true;
  final submitted = <String>[];

  @override
  Future<Json> gasBoard() async => {
    'contentVersion': 1,
    'questions': [
      {
        'id': 'surface',
        'title': 'Calcul de surface',
        'unit': 'L/min',
        'readings': [
          {'label': 'Pression absolue', 'value': '3 bar'},
        ],
        'prompt': 'Arrondis au dixième.',
        'theme': {
          'id': 'pression-debit',
          'title': 'Pression et débit',
          'explanation': 'Le débit dépend de la pression absolue.',
        },
      },
    ],
  };

  @override
  Future<Json> checkGas(int version, String questionId, String answer) async {
    expect(version, 1);
    expect(questionId, 'surface');
    submitted.add(answer);
    if (failNextCheck) {
      failNextCheck = false;
      throw Exception('offline');
    }
    return {
      'correct': answer == '17,6',
      'expected': '17,6',
      'unit': 'L/min',
      'explanation': 'Correction avec les unités.',
    };
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'numeric input, retry, correction and replay in ${brightness.name}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 620);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = _GasApi();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: GasConsumptionPage(clubId: 7, api: api),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(String label) async {
          final target = find.text(label);
          await tester.scrollUntilVisible(
            target,
            80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tap('Pression et débit');
        expect(
          find.text('Le débit dépend de la pression absolue.'),
          findsOneWidget,
        );
        await tap('Pression et débit');
        await tap('Vérifier le calcul');
        expect(find.textContaining('Saisis un nombre'), findsOneWidget);
        for (final key in ['1', '7', ',', '6']) {
          await tap(key);
        }
        await tap('Vérifier le calcul');
        expect(
          find.textContaining('Vérification indisponible'),
          findsOneWidget,
        );
        await tap('Vérifier le calcul');
        expect(api.submitted, ['17,6', '17,6']);
        expect(find.text('Calcul juste'), findsOneWidget);
        await tap('Voir mon bilan');
        await tester.scrollUntilVisible(
          find.text('1 / 1 calculs justes'),
          -80,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('1 / 1 calculs justes'), findsOneWidget);
        await tap('Rejouer');
        final field = find.byType(TextField);
        expect(tester.widget<TextField>(field).controller!.text, '');
        await tester.enterText(field, '12.3');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text('À revoir · 17,6 L/min'), findsOneWidget);
        expect(find.text('Correction avec les unités.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
