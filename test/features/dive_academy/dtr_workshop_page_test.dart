import 'package:asaspp_app/features/dive_academy/presentation/dtr_workshop_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Calcule un scénario et actualise la trame en ${brightness.name}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 680));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const DtrWorkshopPage(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('80 bar'), findsOneWidget);
        expect(find.text('70 bar'), findsOneWidget);
        final briefedDtr = find.widgetWithText(
          TextField,
          'DTR annoncée au briefing',
        );
        await tester.ensureVisible(briefedDtr);
        await tester.enterText(briefedDtr, '12,5');
        await tester.pumpAndSettle();
        expect(find.text('90 bar'), findsOneWidget);
        expect(find.text('80 bar'), findsOneWidget);
        final calculate = find.text('Calculer le scénario');
        await tester.ensureVisible(calculate);
        await tester.tap(calculate);
        await tester.pumpAndSettle();
        expect(
          find.text('DTR théorique · 2 min').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('1800 L ramenés à 1 bar'), findsOneWidget);
        final explanation = find.text('Comprendre les deux calculs');
        await tester.ensureVisible(explanation);
        await tester.tap(explanation);
        await tester.pumpAndSettle();
        expect(find.textContaining('Les deux résultats'), findsOneWidget);
        final scenario = find.widgetWithText(
          DropdownButtonFormField<int>,
          'Scénario fictif',
        );
        await tester.ensureVisible(scenario);
        await tester.tap(find.text('Remontée directe'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Deux paliers fournis').last);
        await tester.pumpAndSettle();
        expect(find.text('DTR théorique · 2 min'), findsNothing);
        await tester.ensureVisible(calculate);
        await tester.tap(calculate);
        await tester.pumpAndSettle();
        expect(
          find.text('DTR théorique · 11 min').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('4500 L ramenés à 1 bar'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
