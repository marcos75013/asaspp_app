import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/equipment_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _EquipmentApi extends Fake implements AcademyGameApi {
  _EquipmentApi({this.scenarios = false});

  final bool scenarios;
  Json? submission;

  @override
  Future<Json> equipmentBoard(String game) async => {
    'contentVersion': 1,
    if (scenarios)
      'scenarios': [
        for (final (id, title) in [('board', 'Départ'), ('pret', 'Bloc prêté')])
          {
            'id': id,
            'title': title,
            'context': 'Contrôle fictif.',
            'zones': [
              {
                'id': 'valve',
                'label': 'Robinetterie',
                'observation': 'Vérification $id',
              },
            ],
          },
      ],

    if (game == 'controle-materiel')
      'zones': [
        {
          'id': 'valve',
          'label': 'Robinetterie',
          'observation': 'Un sifflement.',
        },
        {
          'id': 'strap',
          'label': 'Sangle',
          'observation': 'Le bloc reste en place.',
        },
      ]
    else ...{
      'pieces': [
        {'id': 'gilet', 'label': 'Gilet'},
        {'id': 'bloc', 'label': 'Bloc'},
      ],
      'slots': [
        {'id': 'strap', 'label': 'Fixation'},
        {'id': 'cradle', 'label': 'Support'},
      ],
    },
  };

  @override
  Future<Json> checkEquipment(String game, int version, Json answers) async {
    submission = answers;
    if (game == 'controle-materiel') {
      return {
        'score': 2,
        'total': 2,
        'debrief': 'Fais le point avec ton équipier.',
        'reviews': [
          {
            'id': 'valve',
            'correct': true,
            'anomaly': true,
            'explanation': 'Fuite à signaler.',
          },
        ],
      };
    }
    return {
      'positions': {
        'score': 2,
        'pairs': [
          {'leftId': 'gilet', 'expectedRightId': 'strap', 'correct': true},
        ],
      },
      'sequence': {'satisfied': 1, 'total': 1, 'toReview': []},
    };
  }
}

Future<void> _open(
  WidgetTester tester,
  Brightness brightness,
  EquipmentGame game,
  _EquipmentApi api,
) async {
  await tester.binding.setSurfaceSize(const Size(320, 720));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: EquipmentPage(clubId: 1, game: game, api: api),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Inspection tactile et correction en ${brightness.name}', (
      tester,
    ) async {
      final api = _EquipmentApi();
      await _open(tester, brightness, EquipmentGame.inspection, api);
      await _tap(tester, find.byTooltip('Robinetterie'));
      expect(find.text('Un sifflement.'), findsOneWidget);
      await _tap(tester, find.text('Signaler une anomalie'));
      await _tap(tester, find.text('Sangle'));
      await _tap(tester, find.text('Rien à signaler'));
      await _tap(tester, find.text('Valider l’inspection'));
      expect(api.submission, {
        'decisions': {'valve': true, 'strap': false},
      });
      expect(find.text('2 / 2 décisions correctes'), findsOneWidget);
      await _tap(tester, find.text('Rejouer'));
      expect(find.text('0 / 2 zones contrôlées'), findsOneWidget);
    });

    testWidgets(
      'Placer, retirer et corriger des pièces en ${brightness.name}',
      (tester) async {
        final api = _EquipmentApi();
        await _open(tester, brightness, EquipmentGame.assembly, api);
        final slots = find.widgetWithText(OutlinedButton, 'Fixation · vide');
        final support = find.widgetWithText(OutlinedButton, 'Support · vide');
        expect(
          tester.getTopLeft(support).dy - tester.getBottomLeft(slots).dy,
          greaterThanOrEqualTo(8),
        );
        await _tap(tester, find.text('Gilet'));
        await _tap(tester, find.text('Support · vide'));
        await _tap(tester, find.text('Retirer la dernière pièce'));
        await _tap(tester, find.text('Bloc'));
        await _tap(tester, find.byTooltip('Support'));
        await _tap(tester, find.text('Gilet'));
        await _tap(tester, find.text('Fixation · vide'));
        await _tap(tester, find.text('Vérifier le montage'));
        expect(api.submission, {
          'placements': [
            {'pieceId': 'bloc', 'slotId': 'cradle'},
            {'pieceId': 'gilet', 'slotId': 'strap'},
          ],
        });
        expect(
          find.text(
            '2 / 2 pièces bien placées · 1 / 1 repères d’ordre respectés',
          ),
          findsOneWidget,
        );
        await _tap(tester, find.text('Rejouer'));
        expect(find.text('0 / 2 pièces placées'), findsOneWidget);
      },
    );
  }

  testWidgets('Changer de situation remet les choix à zéro', (tester) async {
    final api = _EquipmentApi(scenarios: true);
    await _open(tester, Brightness.dark, EquipmentGame.inspection, api);
    await _tap(tester, find.byTooltip('Robinetterie'));
    await _tap(tester, find.text('Signaler une anomalie'));

    await _tap(tester, find.byType(DropdownButtonFormField<int>));
    await _tap(tester, find.text('2 · Bloc prêté').last);
    expect(find.text('0 / 1 zones contrôlées'), findsOneWidget);
    await _tap(tester, find.byTooltip('Robinetterie'));
    expect(find.text('Vérification pret'), findsOneWidget);
    await _tap(tester, find.text('Rien à signaler'));
    await _tap(tester, find.text('Valider l’inspection'));
    expect(api.submission, {
      'scenarioId': 'pret',
      'decisions': {'valve': false},
    });
  });

  testWidgets('Glisser une pièce vers une cible illustrée', (tester) async {
    final api = _EquipmentApi();
    await _open(tester, Brightness.light, EquipmentGame.assembly, api);
    final from = tester.getCenter(find.text('Bloc'));
    final to = tester.getCenter(find.byTooltip('Support'));
    final drag = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 650));
    await drag.moveTo(to);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('Support · Bloc'), findsOneWidget);
  });
}
