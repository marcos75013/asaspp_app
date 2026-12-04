import '../../../core/config/api_config.dart';

class AdminAlbumPhoto {
  final int id;
  final String url;
  final String originalFilename;

  const AdminAlbumPhoto({
    required this.id,
    required this.url,
    required this.originalFilename,
  });

  factory AdminAlbumPhoto.fromJson(
    Map<String, dynamic> json, {
    ApiConfig apiConfig = const ApiConfig(),
  }) => AdminAlbumPhoto(
    id: (json['id'] as num).toInt(),
    url: apiConfig.resolveUrl(json['url'] as String? ?? ''),
    originalFilename: json['originalFilename'] as String? ?? 'Photo',
  );
}

class AdminAlbum {
  final int id;
  final String title;
  final String description;
  final bool published;
  final int? coverPhotoId;
  final List<AdminAlbumPhoto> photos;

  const AdminAlbum({
    required this.id,
    required this.title,
    required this.description,
    required this.published,
    required this.coverPhotoId,
    required this.photos,
  });

  factory AdminAlbum.fromJson(Map<String, dynamic> json) => AdminAlbum(
    id: (json['id'] as num).toInt(),
    title: json['title'] as String? ?? '',
    description: json['description'] as String? ?? '',
    published: json['published'] as bool? ?? false,
    coverPhotoId: (json['coverPhotoId'] as num?)?.toInt(),
    photos: (json['photos'] as List<dynamic>? ?? const [])
        .map((photo) => AdminAlbumPhoto.fromJson(
              Map<String, dynamic>.from(photo as Map),
            ))
        .toList(),
  );

  AdminAlbumPhoto? get coverPhoto {
    if (photos.isEmpty) return null;
    return photos.cast<AdminAlbumPhoto?>().firstWhere(
      (photo) => photo?.id == coverPhotoId,
      orElse: () => photos.first,
    );
  }
}
