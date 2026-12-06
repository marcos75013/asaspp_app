import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/briefing_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _BoardApi extends Fake implements AcademyGameApi {
  List<String>? submitted;

  @override
  Future<Json> briefingBoard() async => {
    'contentVersion': 1,
    'scenarios': [
      {
        'id': 'site',
        'title': 'Un site',
        'context': 'Premier scénario',
        'examples': {
          'goals': 'On garde un parcours court.',
          'frame': 'Le directeur confirme le secteur.',
        },
        'cards': [
          {'id': 'goals', 'label': 'Objectifs'},
          {'id': 'frame', 'label': 'Consignes'},
        ],
      },
      {
        'id': 'team',
        'title': 'Un équipier',
        'context': 'Deuxième scénario',
        'cards': [
          {'id': 'signs', 'label': 'Signes'},
        ],
      },
    ],
  };

  @override
  Future<Json> checkBriefing(
    int version,
    String scenario,
    List<String> order,
  ) async {
    submitted = order;
    final passed = order.first == 'frame';
    return {
      'satisfied': passed ? 1 : 0,
      'total': 1,
      'suggestedOrder': ['frame', 'goals'],
      'toReview': [
        if (!passed) {'explanation': 'Les consignes encadrent les objectifs.'},
      ],
    };
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Corriger, modifier et rejouer le briefing en ${brightness.name}',
      (tester) async {
        final api = _BoardApi();
        await tester.binding.setSurfaceSize(const Size(320, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: BriefingPage(clubId: 1, api: api),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tap(Finder item) async {
          await tester.ensureVisible(item);
          await tester.tap(item);
          await tester.pumpAndSettle();
        }

        await tap(find.text('Consignes'));
        expect(
          find.text('« Le directeur confirme le secteur. »'),
          findsOneWidget,
        );
        await tap(find.text('Valider le briefing'));
        expect(
          find.text('Correction du briefing').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Un ordre possible'), findsOneWidget);
        expect(find.text('1. Consignes'), findsOneWidget);
        expect(
          find.text('• Les consignes encadrent les objectifs.'),
          findsOneWidget,
        );
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tap(find.byTooltip('Monter Consignes'));
        expect(
          find.text('« Le directeur confirme le secteur. »'),
          findsOneWidget,
        );
        await tap(find.text('Valider le briefing'));
        expect(api.submitted, ['frame', 'goals']);
        expect(find.text('Ton briefing tient la route'), findsOneWidget);
        expect(find.text('Le briefing que tu as construit'), findsOneWidget);
        expect(
          tester.getTopLeft(find.widgetWithText(OutlinedButton, 'Rejouer')).dy,
          greaterThanOrEqualTo(
            tester
                    .getBottomLeft(
                      find.widgetWithText(FilledButton, 'Valider le briefing'),
                    )
                    .dy +
                10,
          ),
        );
        await tap(find.text('Rejouer'));
        expect(
          tester.getTopLeft(find.text('Objectifs')).dy,
          lessThan(tester.getTopLeft(find.text('Consignes')).dy),
        );
        await tap(find.byType(DropdownButton<int>));
        await tap(find.text('Un équipier').last);
        expect(
          find.text('« Le directeur confirme le secteur. »'),
          findsNothing,
        );
        expect(find.text('Deuxième scénario'), findsOneWidget);
        expect(find.text('Signes'), findsOneWidget);
      },
    );
  }

  testWidgets('La poignée déplace une carte', (tester) async {
    final api = _BoardApi();
    await tester.pumpWidget(
      MaterialApp(home: BriefingPage(clubId: 1, api: api)),
    );
    await tester.pumpAndSettle();
    final handles = find.byIcon(Icons.drag_indicator);
    final drag = await tester.startGesture(tester.getCenter(handles.last));
    await tester.pump(const Duration(milliseconds: 650));
    await drag.moveBy(const Offset(0, -150));
    await tester.pump(const Duration(milliseconds: 150));
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Consignes')).dy,
      lessThan(tester.getTopLeft(find.text('Objectifs')).dy),
    );
  });
}
