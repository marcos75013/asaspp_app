import 'dart:convert';
import 'dart:ui' as ui;

import 'package:asaspp_app/features/dive_academy/data/academy_game_api.dart';
import 'package:asaspp_app/features/dive_academy/presentation/marine_biology_page.dart';
import 'package:asaspp_app/features/dive_academy/presentation/marine_figure.dart';
import 'package:asaspp_app/features/dive_academy/presentation/marine_memory.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends Fake implements AcademyGameApi {
  bool failed = true;
  @override
  Future<Json> exerciseBoard(String id) async => {
    'contentVersion': 1,
    'memory': [
      'v01',
      'v02',
      'v03',
      'v04',
      'v05',
      'v06',
      'v07',
      'v08',
      'v09',
      'v10',
      'v11',
      'v12',
    ],
    'questions': [
      for (final mode in ['reconnaissance', 'habitats', 'protection'])
        {
          'id': mode,
          'mode': mode,
          'figure': 'v03',
          'clue': 'Huit bras',
          'prompt': 'Observe',
          'options': [
            {'id': 'poulpe', 'label': 'Poulpe'},
            {'id': 'murene', 'label': 'Murène'},
          ],
        },
    ],
  };
  @override
  Future<Json> checkExercise(String game, int version, Json data) async {
    expect(game, 'biologie-marine');
    if (failed) {
      failed = false;
      throw StateError('offline');
    }
    return {
      'correct': data['choice'] == 'poulpe',
      'explanation': 'Le poulpe a huit bras.',
      'source': {
        'title': 'DORIS',
        'version': 'Consultée le 5 décembre 2026',
        'url': 'https://doris.ffessm.fr',
      },
    };
  }
}

class _PhotoBundle extends CachingAssetBundle {
  _PhotoBundle(this.credits);
  final String credits;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) {
    if (key == 'assets/dive_academy/marine/credits.json') {
      return SynchronousFuture(credits);
    }
    return rootBundle.loadString(key, cache: cache);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Every credited marine photo is bundled in a landscape WebP', () async {
    const directory = 'assets/dive_academy/marine';
    final data =
        jsonDecode(await rootBundle.loadString('$directory/credits.json'))
            as List<dynamic>;
    final expected = List.generate(
      12,
      (i) => 'v${(i + 1).toString().padLeft(2, '0')}',
    );
    expect(data.map((photo) => photo['id']), orderedEquals(expected));
    for (final id in expected) {
      final image = await rootBundle.load('$directory/$id.webp');
      final codec = await ui.instantiateImageCodec(image.buffer.asUint8List());
      try {
        final frame = await codec.getNextFrame();
        try {
          expect(frame.image.width * 9, frame.image.height * 16);
          expect(frame.image.width, inInclusiveRange(1200, 1600));
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'Marine identification, retry, modes and replay in ${brightness.name}',
      (t) async {
        t.view.physicalSize = const Size(360, 900);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final credits = await t.runAsync(
          () =>
              rootBundle.loadString('assets/dive_academy/marine/credits.json'),
        );
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: DefaultAssetBundle(
              bundle: _PhotoBundle(credits!),
              child: MarineBiologyPage(clubId: 1, api: _Api()),
            ),
          ),
        );
        await t.pumpAndSettle();
        Future<void> tap(String label) async {
          final finder = find.text(label);
          if (finder.evaluate().isEmpty) {
            await t.scrollUntilVisible(finder, 150);
          }
          await t.ensureVisible(finder);
          await t.pumpAndSettle();
          await t.tap(finder);
          await t.pumpAndSettle();
        }

        expect(find.text('Poulpe commun · Octopus vulgaris'), findsNothing);
        await tap('Crédits photographiques');
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Fiche d’origine'), findsWidgets);
        await tap('Fermer');
        if (find.text('Poulpe').evaluate().isEmpty) {
          await t.scrollUntilVisible(find.text('Poulpe'), -150);
        }
        await tap('Poulpe');
        await tap('Vérifier');
        expect(
          find.textContaining('Ta sélection est conservée'),
          findsOneWidget,
        );
        await tap('Vérifier');
        expect(find.text('Le poulpe a huit bras.'), findsOneWidget);
        expect(find.text('DORIS'), findsOneWidget);
        await tap('Voir mon bilan');
        expect(find.text('1 / 1 réponses justes'), findsOneWidget);
        await tap('Rejouer');
        expect(find.text('Bonne réponse'), findsNothing);
        await t.scrollUntilVisible(find.text('Habitats'), -150);
        await tap('Habitats');
        expect(find.text('Question 1 sur 1'), findsOneWidget);
        await tap('Protection');
        await tap('Memory');
        expect(find.byType(MarineMemory), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'Memory retains mistakes, matches all pairs and resets in ${brightness.name}',
      (t) async {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: SingleChildScrollView(
                child: MarineMemory(
                  figures: List.generate(
                    12,
                    (i) => 'v${(i + 1).toString().padLeft(2, '0')}',
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        // Reveal distinct cards, read their illustrations, then dismiss a mismatch.
        final byFigure = <String, List<int>>{};
        for (var i = 0; i < 12; i++) {
          final target = find.byKey(ValueKey('marine-card-$i'));
          await t.ensureVisible(target);
          await t.pumpAndSettle();
          await t.tap(target);
          await t.pumpAndSettle();
          final figures = t
              .widgetList<MarineFigure>(find.byType(MarineFigure))
              .toList();
          if (figures.isNotEmpty) {
            // The currently revealed figure belongs to the card just touched.
            final figure = t
                .widget<MarineFigure>(
                  find.descendant(
                    of: target,
                    matching: find.byType(MarineFigure),
                  ),
                )
                .figure;
            byFigure.putIfAbsent(figure, () => []).add(i);
          }
          final dismiss = find.text('Masquer ces deux cartes');
          if (dismiss.evaluate().isNotEmpty) {
            await t.ensureVisible(dismiss);
            await t.pumpAndSettle();
            await t.tap(dismiss);
            await t.pumpAndSettle();
          }
        }
        expect(byFigure.length, 6);
        for (final indices in byFigure.values) {
          expect(indices.length, 2);
          for (final i in indices) {
            final target = find.byKey(ValueKey('marine-card-$i'));
            await t.ensureVisible(target);
            await t.pumpAndSettle();
            await t.tap(target);
            await t.pumpAndSettle();
          }
        }
        expect(
          find.text('Toutes les paires sont retrouvées !'),
          findsOneWidget,
        );
        final reset = find.text('Nouvelle série');
        await t.ensureVisible(reset);
        await t.pumpAndSettle();
        await t.tap(reset);
        await t.pumpAndSettle();
        expect(find.text('0 / 6 paires · 0 essais'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
