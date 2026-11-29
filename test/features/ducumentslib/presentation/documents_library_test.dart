import 'package:asaspp_app/core/widgets/pulse_page_header.dart';
import 'package:asaspp_app/features/context/data/models/mobile_association_model.dart';
import 'package:asaspp_app/features/ducumentslib/data/models/association_document_model.dart';
import 'package:asaspp_app/features/ducumentslib/data/services/documents_repository.dart';
import 'package:asaspp_app/features/ducumentslib/presentation/documents_library_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeDocuments implements DocumentsRepository {
  int opened = 0;
  @override
  Future<List<DocumentCategoryModel>> getCategories() async => [
    const DocumentCategoryModel(id: 3, name: 'Formation'),
  ];
  @override
  Future<List<AssociationDocumentModel>> getPublishedDocuments() async => [
    AssociationDocumentModel(
      id: 1,
      categoryId: 3,
      categoryName: 'Formation',
      title: 'Règlement',
      description: '',
      originalFilename: 'reglement.pdf',
      contentType: 'application/pdf',
      fileSize: 10,
      createdAt: DateTime(2026),
    ),
    AssociationDocumentModel(
      id: 2,
      categoryId: null,
      categoryName: 'Sans catégorie',
      title: 'Fédération',
      description: '',
      originalFilename: '',
      contentType: 'text/uri-list',
      fileSize: 0,
      createdAt: DateTime(2026),
      externalUrl: 'https://example.org',
    ),
  ];
  @override
  Future<void> openFile(AssociationDocumentModel document) async {
    opened = document.id;
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Bibliothèque, recherche, filtre et ouverture en $brightness', (
      tester,
    ) async {
      final repo = FakeDocuments();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: DocumentsLibraryPage(
            repository: repo,
            launch: (
              association: MobileAssociationModel.fromJson({
                'id': 4,
                'name': 'Club Pulse',
                'logoUrl': '/club/logo.png',
              }),
              alerts: null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final header = tester.widget<PulsePageHeader>(
        find.byType(PulsePageHeader),
      );
      expect(header.logoUrl, '/club/logo.png');
      expect(find.text('Club Pulse'), findsOneWidget);
      expect(find.text('2 ressources'), findsOneWidget);
      expect(find.text('Formation · PDF'), findsOneWidget);
      expect(find.text('Sans catégorie · Lien externe'), findsOneWidget);
      await tester.tap(find.text('Formation'));
      await tester.pumpAndSettle();
      expect(find.text('Fédération'), findsNothing);
      expect(find.text('1 ressource'), findsOneWidget);
      await tester.tap(find.text('Règlement'));
      await tester.pump();
      expect(repo.opened, 1);
      await tester.tap(find.text('Tous'));
      await tester.enterText(find.byType(TextField), 'fédé');
      await tester.pumpAndSettle();
      expect(find.text('Fédération'), findsOneWidget);
      expect(find.text('Règlement'), findsNothing);
    });
  }
}
