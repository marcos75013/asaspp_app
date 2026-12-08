extension GalleryImageUrl on String {
  String? get galleryThumbnail => _galleryVariant('thumb');
  String? get galleryPreview => _galleryVariant('preview');

  String? _galleryVariant(String variant) {
    final original = Uri.tryParse(this);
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
