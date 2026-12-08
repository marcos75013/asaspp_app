import 'package:asaspp_app/core/widgets/pulse_navigation_bar.dart';
import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('loads the selected image and retains its proportions', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AssociationNavigationIcon(
          imageUrl: '/navigation-images/example',
          fallback: Icons.home,
        ),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.contain);
    expect(
      (image.image as NetworkImage).url,
      endsWith('/navigation-images/example'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('uses the tab icon when no image is selected', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AssociationNavigationIcon(fallback: Icons.home)),
    );
    expect(find.byIcon(Icons.home), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('keeps every tab usable with large text and a bottom inset', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
            padding: const EdgeInsets.only(bottom: 24),
          ),
          child: child!,
        ),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: const ColoredBox(color: Colors.red, child: SizedBox.expand()),
            bottomNavigationBar: PulseNavigationBar(
              selectedIndex: selected,
              onSelected: (index) => setState(() => selected = index),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bar = find.byType(PulseNavigationBar);
    final rail = find.byType(CircleNavBar);
    final body = find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == Colors.red,
    );
    expect(tester.getRect(body).bottom, tester.getRect(bar).top);
    expect(tester.getRect(rail).bottom, 676);
    expect(tester.getRect(find.byType(AssociationNavigationIcon)).left, 0);
    for (final label in ['Accueil', 'Agenda', 'Club', 'Services', 'Annonces']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Annonces'));
    await tester.pumpAndSettle();
    expect(selected, 4);
    expect(tester.getRect(find.byType(AssociationNavigationIcon)).right, 320);
    expect(tester.getRect(find.text('Annonces')).top, greaterThan(600));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'keeps the outer tabs clear of iPhone corners with zero reported inset',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2),
              padding: EdgeInsets.zero,
            ),
            child: child!,
          ),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: const ColoredBox(
                color: Colors.red,
                child: SizedBox.expand(),
              ),
              bottomNavigationBar: PulseNavigationBar(
                selectedIndex: selected,
                onSelected: (index) => setState(() => selected = index),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = find.byType(PulseNavigationBar);
      final rail = find.byType(CircleNavBar);
      final body = find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == Colors.red,
      );
      expect(tester.getRect(body).bottom, tester.getRect(bar).top);
      final railRect = tester.getRect(rail);
      expect(railRect.left, 10);
      expect(railRect.right, 310);
      expect(railRect.bottom, 680);
      expect(tester.getRect(find.text('Accueil')).left, greaterThan(10));
      expect(tester.getRect(find.text('Annonces')).right, lessThan(310));
      for (final label in [
        'Accueil',
        'Agenda',
        'Club',
        'Services',
        'Annonces',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Annonces'));
      await tester.pumpAndSettle();
      expect(selected, 4);
      expect(tester.getRect(find.text('Annonces')).right, lessThan(310));
      expect(tester.getRect(find.text('Annonces')).bottom, lessThan(680));
      expect(tester.getRect(find.text('Annonces')).top, greaterThan(600));
      expect(tester.takeException(), isNull);
    },
  );
}
