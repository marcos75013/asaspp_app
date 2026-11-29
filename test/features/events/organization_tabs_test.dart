import 'package:asaspp_app/features/events/data/models/association_about.dart';
import 'package:asaspp_app/features/events/data/services/association_about_repository.dart';
import 'package:asaspp_app/features/events/presentation/pages/about_us_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Directory implements AssociationAboutRepository {
  @override
  Future<AssociationAbout> load() async => AssociationAbout.fromJson({
    'associationId': 1,
    'presentation': {'configured': true},
    'organization': {
      'members': [
        {'id': 1, 'name': 'Camille Roy', 'level': 'N3'},
        {'id': 2, 'name': 'Alex Dupont', 'level': 'MF1'},
        {'id': 3, 'name': 'Lou Martin'},
      ],
      'sections': [
        {
          'id': 'BUREAU',
          'positions': [
            {'id': 'a', 'title': 'Présidence', 'membershipId': 1},
          ],
        },
        {
          'id': 'ENCADREMENT',
          'positions': [
            {'id': 'b', 'title': 'Encadrement technique', 'membershipId': 2},
          ],
        },
      ],
    },
  });
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Organigramme en thème ${brightness.name}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: AboutUsPage(repository: _Directory()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Organigramme'), findsOneWidget);
      expect(find.text('Camille Roy'), findsOneWidget);
      expect(find.text('Présidence\nNiveau · N3'), findsOneWidget);
      expect(find.text('Lou Martin'), findsNothing);
      await tester.tap(find.text('Moniteurs'));
      await tester.pumpAndSettle();
      expect(find.text('Alex Dupont'), findsOneWidget);
      expect(find.text('Niveau · MF1'), findsOneWidget);
      expect(find.text('Camille Roy'), findsNothing);
      expect(find.textContaining('Encadrement technique'), findsNothing);
      await tester.tap(find.text('Membres'));
      await tester.pumpAndSettle();
      expect(find.text('Camille Roy'), findsOneWidget);
      expect(find.text('Lou Martin'), findsOneWidget);
      expect(find.text('Niveau non renseigné'), findsOneWidget);
      expect(find.textContaining('Présidence'), findsNothing);
    });
  }
}
