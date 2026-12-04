class AdminAlbum {
  const AdminAlbum({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.outingDate,
    required this.published,
    required this.coverPhotoId,
    required this.photos,
  });

  final int id;
  final String title;
  final String description;
  final String category;
  final String outingDate;
  final bool published;
  final int? coverPhotoId;
  final List<AdminAlbumPhoto> photos;

  factory AdminAlbum.fromJson(Map<String, dynamic> json) => AdminAlbum(
    id: (json['id'] as num).toInt(),
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    category: json['category'] as String? ?? '',
    outingDate: json['outingDate'] as String? ?? '',
    published: json['published'] == true,
    coverPhotoId: (json['coverPhotoId'] as num?)?.toInt(),
    photos: [
      for (final photo in json['photos'] as List? ?? const [])
        AdminAlbumPhoto(
          id: (photo['id'] as num).toInt(),
          url: photo['url'] as String,
          name: photo['originalFilename'] as String? ?? 'Photo',
        ),
    ],
  );
}

class AdminAlbumPhoto {
  const AdminAlbumPhoto({
    required this.id,
    required this.url,
    required this.name,
  });

  final int id;
  final String url;
  final String name;

  String? get thumbnailUrl => _variantUrl('thumb');
  String? get previewUrl => _variantUrl('preview');

  String? _variantUrl(String variant) {
    final original = Uri.tryParse(url);
    final segments = original?.pathSegments;
    if (original == null ||
        segments == null ||
        segments.length != 5 ||
        segments[0] != 'uploads' ||
        segments[1] != 'gallery') {
      return null;
    }
    return original
        .replace(
          pathSegments: [
            'uploads',
            'gallery-preview',
            ...segments.skip(2),
            variant,
          ],
        )
        .toString();
  }
}
