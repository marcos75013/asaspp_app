import 'dart:typed_data';

import 'package:asaspp_app/features/home_page_admin/data/admin_album.dart';
import 'package:asaspp_app/features/home_page_admin/data/admin_api.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/create_album_form.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

class _AlbumApi extends AdminApi {
  final batches = <int>[];
  final deletedPhotos = <int>[];
  final photos = [
    const AdminAlbumPhoto(
      id: 1,
      name: 'Fosse.jpg',
      url: '/uploads/gallery/4/8/test.jpg',
    ),
  ];
  Map<String, dynamic>? updated;
  int? deletedAlbum;
  int? cover;
  bool failSecondBatch = false;

  AdminAlbum get album => AdminAlbum(
    id: 8,
    title: 'Sortie en fosse',
    description: 'Album du club',
    category: 'Plongée',
    outingDate: '2026-11-29',
    published: false,
    coverPhotoId: cover,
    photos: List.of(photos),
  );

  @override
  Future<AdminAlbum> addAlbumPhotos(int id, List<MultipartFile> files) async {
    batches.add(files.fold<int>(0, (total, file) => total + file.length));
    if (failSecondBatch && batches.length == 2) {
      throw StateError('upload failed');
    }
    for (final file in files) {
      photos.add(
        AdminAlbumPhoto(
          id: photos.length + 1,
          url: '/photo.jpg',
          name: file.filename!,
        ),
      );
    }
    return album;
  }

  @override
  Future<void> updateAlbum(int id, Map<String, dynamic> fields) async {
    updated = fields;
  }

  @override
  Future<void> deleteAlbum(int id) async => deletedAlbum = id;

  @override
  Future<void> deleteAlbumPhoto(int id, int photoId) async {
    deletedPhotos.add(photoId);
    photos.removeWhere((photo) => photo.id == photoId);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      140,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  } else {
    await tester.ensureVisible(finder);
  }
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'affiche les miniatures à la demande sans charger les originaux',
    (tester) async {
      final api = _AlbumApi();
      for (var index = 2; index <= 100; index++) {
        api.photos.add(
          AdminAlbumPhoto(
            id: index,
            name: 'Photo $index',
            url: '/uploads/gallery/4/8/photo-$index.jpg',
          ),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          home: CreateAlbumForm(api: api, album: api.album),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('100/100 photos dans l’album'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.text('Fosse.jpg'), findsNothing);
      final preview = find.byTooltip('Voir la photo Fosse.jpg');
      await _tap(tester, preview);
      expect(find.text('Aperçu de la photo'), findsOneWidget);
      final urls = tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => (image.image as NetworkImage).url)
          .toList();
      expect(urls, anyElement(endsWith('/test.jpg/thumb')));
      expect(urls, anyElement(endsWith('/test.jpg/preview')));
      expect(
        urls.every((url) => url.contains('/uploads/gallery-preview/')),
        isTrue,
      );
      expect(urls.length, lessThan(100));
      await _tap(tester, find.text('Fermer'));
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets('refuse 51 photos puis reprend les lots après un échec', (
    tester,
  ) async {
    final api = _AlbumApi()..failSecondBatch = true;
    final image = XFile.fromData(
      Uint8List(10 * 1024 * 1024),
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
    );
    var count = 51;
    await tester.pumpWidget(
      MaterialApp(
        home: CreateAlbumForm(
          api: api,
          album: api.album,
          pickPhotos: () async => List.filled(count, image),
        ),
      ),
    );
    final choose = find.text('Choisir des photos');
    final save = find.text('Enregistrer');
    await _tap(tester, choose);
    expect(
      find.text('Choisis au maximum 50 photos pour cet envoi.'),
      findsOneWidget,
    );
    expect(api.batches, isEmpty);
    count = 2;
    await _tap(tester, choose);
    await _tap(tester, save);
    expect(api.photos, hasLength(2));
    expect(find.text('1 photo(s) à envoyer'), findsOneWidget);
    await _tap(tester, save);
    expect(api.photos, hasLength(3));
    expect(api.batches, List.filled(3, 10 * 1024 * 1024));
    expect(api.updated?['outingDate'], '2026-11-29');
    expect(api.updated?['category'], 'Plongée');
    expect(api.updated?['published'], false);
  });

  testWidgets('demande confirmation avant de retirer une photo ou un album', (
    tester,
  ) async {
    final api = _AlbumApi();
    await tester.pumpWidget(
      MaterialApp(
        home: CreateAlbumForm(api: api, album: api.album),
      ),
    );
    await _tap(tester, find.byTooltip('Gérer Fosse.jpg'));
    await _tap(tester, find.text('Supprimer la photo'));
    await _tap(tester, find.text('Annuler'));
    expect(api.deletedPhotos, isEmpty);
    await _tap(tester, find.byTooltip('Gérer Fosse.jpg'));
    await _tap(tester, find.text('Supprimer la photo'));
    await _tap(tester, find.text('Supprimer'));
    expect(api.deletedPhotos, [1]);
    expect(find.text('0/100 photos dans l’album'), findsOneWidget);
    await _tap(tester, find.text('Supprimer l’album'));
    await _tap(tester, find.text('Supprimer'));
    expect(api.deletedAlbum, 8);
  });
}
