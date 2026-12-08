import 'package:asaspp_app/features/paiement/data/payment_links.dart';
import 'package:asaspp_app/features/paiement/presentation/pages/payment_list_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePayments implements PaymentLinksRepository {
  final List<PaymentLink> links;
  final bool fail;
  FakePayments(this.links, {this.fail = false});
  @override
  Future<List<PaymentLink>> list() async {
    if (fail) throw Exception('network');
    return links;
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Chaque carte ouvre son URL externe en $brightness', (
      tester,
    ) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final calls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final links = [
        PaymentLink.fromJson({
          'id': 9,
          'title': 'Licence N1',
          'url': 'https://example.org/licence?id=9',
          'description': '  Licence de plongée  ',
        }),

        PaymentLink(
          id: 2,
          title: 'Cotisation annuelle',
          url: 'https://example.org/cotisation?id=2',
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: PaymentListPage(repository: FakePayments(links)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.widgetWithText(Card, 'Licence N1'),
          matching: find.text('Licence de plongée'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.widgetWithText(Card, 'Cotisation annuelle'),
          matching: find.text('example.org'),
        ),
        findsOneWidget,
      );
      for (final link in links.reversed) {
        final button = find.descendant(
          of: find.widgetWithText(Card, link.title),
          matching: find.byType(OutlinedButton),
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
      }
      expect(
        calls.map((c) => c.arguments['url']),
        links.reversed.map((l) => l.url),
      );
      expect(calls.map((c) => c.arguments['useWebView']), everyElement(false));
    });
  }
  testWidgets('présente un état vide et une erreur avec relance', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: PaymentListPage(repository: FakePayments([]))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aucun lien de paiement disponible.'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentListPage(
          key: const ValueKey('error'),
          repository: FakePayments([], fail: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Impossible de charger les paiements.'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });
}
