import 'package:asaspp_app/features/home_page_admin/data/admin_api.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/album_management_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeGalleryAdmin extends AdminApi {
  @override
  Future<List<Map<String, dynamic>>> listAlbums() async => [
    {
      'id': 7,
      'title': 'Sortie en mer',
      'description': 'Souvenirs',
      'published': true,
      'coverPhotoId': null,
      'photos': <dynamic>[],
    },
  ];
}

void main() {
  testWidgets('affiche les albums à gérer et la limite', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AlbumManagementPage(api: FakeGalleryAdmin())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sortie en mer'), findsOneWidget);
    expect(find.textContaining('0/50 photos'), findsOneWidget);
    expect(find.textContaining('jusqu’à 50 photos'), findsOneWidget);
    expect(find.text('Gérer'), findsOneWidget);
  });
}
