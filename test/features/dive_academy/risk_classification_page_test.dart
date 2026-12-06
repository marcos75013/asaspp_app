import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/risk_classification_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _RiskApi extends Fake implements AcademyGameApi {
  Map<String, String>? selection;
  Map<String, String>? decisions;
  bool offline = true;
  bool withRounds = false;
  String? submittedRound;

  Json _board() => {
    'contentVersion': 1,
    'cards': [
      {'id': 'fatigue', 'label': 'Fatigue'},
      {'id': 'courant', 'label': 'Courant'},
    ],
    'categories': [
      {'id': 'humain', 'label': 'Facteurs humains'},
      {'id': 'milieu', 'label': 'Environnement'},
    ],
    'situations': [
      {
        'id': 'fuite',
        'title': 'Une fuite',
        'context': 'Aucun remplacement contrôlé.',
      },
    ],
    'actions': [
      {'id': 'reporter', 'label': 'Reporter la plongée'},
    ],
  };

  @override
  Future<Json> riskBoard() async {
    final board = _board();
    if (withRounds) {
      board['rounds'] = [
        {...board, 'id': 'board', 'title': 'Avant le départ'},
        {...board, 'id': 'quai', 'title': 'Contrôles sur le quai'},
      ];
    }
    return board;
  }

  @override
  Future<Json> checkExercise(String game, int version, Json answers) {
    expect(game, 'risques-de-plongee');
    submittedRound = answers['scenarioId'] as String;
    return checkRisks(
      version,
      Map<String, String>.from(answers['classification']),
      Map<String, String>.from(answers['decisions']),
    );
  }

  @override
  Future<Json> checkRisks(
    int version,
    Map<String, String> classification,
    Map<String, String> decisions,
  ) async {
    if (offline) throw StateError('offline');
    selection = classification;
    this.decisions = decisions;
    return {
      'score': 2,
      'total': 2,
      'classifications': [
        {
          'id': 'fatigue',
          'correct': true,
          'expected': 'humain',
          'explanation': 'État de l’équipier.',
        },
      ],
      'decisions': [
        {
          'id': 'fuite',
          'correct': true,
          'expected': 'reporter',
          'explanation': 'Aucune solution vérifiée.',
        },
      ],
    };
  }
}

Future<void> _open(
  WidgetTester tester,
  Brightness brightness,
  _RiskApi api,
) async {
  await tester.binding.setSurfaceSize(const Size(320, 720));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: RiskClassificationPage(clubId: 1, api: api),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final item = find.text(label);
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Classer, modifier, corriger et rejouer en ${brightness.name}',
      (tester) async {
        final api = _RiskApi();
        await _open(tester, brightness, api);
        await _tap(tester, 'Fatigue');
        await _tap(tester, 'Environnement');
        await _tap(tester, 'Fatigue · Environnement');
        await _tap(tester, 'Facteurs humains');
        await _tap(tester, 'Courant');
        await _tap(tester, 'Environnement');
        await _tap(tester, 'Reporter la plongée');
        await _tap(tester, 'Vérifier le tri');
        expect(find.textContaining('Tes choix sont conservés'), findsOneWidget);
        api.offline = false;
        await _tap(tester, 'Vérifier le tri');
        expect(api.selection, {'fatigue': 'humain', 'courant': 'milieu'});
        expect(api.decisions, {'fuite': 'reporter'});
        expect(find.text('2 / 2 cartes bien classées'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Rejouer'), 150);
        await _tap(tester, 'Rejouer');
        expect(find.text('0 / 2 cartes classées'), findsOneWidget);
      },
    );
  }

  testWidgets('Le tri est envoyé au bon scénario', (tester) async {
    final api = _RiskApi()
      ..offline = false
      ..withRounds = true;
    await _open(tester, Brightness.dark, api);
    await _tap(tester, 'Avant le départ');
    await tester.tap(find.text('Contrôles sur le quai').last);
    await tester.pumpAndSettle();
    expect(find.text('Situation 2 sur 2'), findsOneWidget);
    await _tap(tester, 'Fatigue');
    await _tap(tester, 'Facteurs humains');
    await _tap(tester, 'Courant');
    await _tap(tester, 'Environnement');
    await _tap(tester, 'Reporter la plongée');
    await _tap(tester, 'Vérifier le tri');
    expect(api.submittedRound, 'quai');
    expect(find.text('2 / 2 cartes bien classées'), findsOneWidget);
  });

  testWidgets('Déposer une carte sur une famille', (tester) async {
    await _open(tester, Brightness.light, _RiskApi());
    final from = tester.getCenter(find.text('Courant'));
    final to = tester.getCenter(find.text('Environnement'));
    final pointer = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 650));
    await pointer.moveTo(to);
    await tester.pump();
    await pointer.up();
    await tester.pumpAndSettle();
    expect(find.text('Courant · Environnement'), findsOneWidget);
  });

  testWidgets('Classer au clavier et retrouver la carte', (tester) async {
    await _open(tester, Brightness.dark, _RiskApi());
    bool focused(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .focusNode!
        .hasFocus;
    Future<void> key(LogicalKeyboardKey value) async {
      await tester.sendKeyEvent(value);
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 5 && !focused('Fatigue'); i++) {
      await key(LogicalKeyboardKey.tab);
    }
    expect(focused('Fatigue'), isTrue);
    await key(LogicalKeyboardKey.enter);
    await key(LogicalKeyboardKey.tab);
    await key(LogicalKeyboardKey.tab);
    await key(LogicalKeyboardKey.enter);
    expect(focused('Fatigue · Facteurs humains'), isTrue);
    expect(
      find.textContaining('Fatigue classé dans Facteurs humains'),
      findsOneWidget,
    );
  });
}
