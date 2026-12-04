import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/admin_album.dart';
import '../../data/admin_api.dart';

class EditAlbumPage extends StatefulWidget {
  final AdminAlbum album;
  final AdminApi api;

  const EditAlbumPage({super.key, required this.album, required this.api});

  @override
  State<EditAlbumPage> createState() => _EditAlbumPageState();
}

class _EditAlbumPageState extends State<EditAlbumPage> {
  static const maxPhotos = 50;
  late final title = TextEditingController(text: widget.album.title);
  late final description = TextEditingController(text: widget.album.description);
  late AdminAlbum album = widget.album;
  late bool published = widget.album.published;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final data = await widget.api.listAlbums();
    final updated = data.map(AdminAlbum.fromJson).firstWhere((item) => item.id == album.id);
    if (mounted) setState(() => album = updated);
  }

  Future<void> _saveDetails() async {
    if (title.text.trim().isEmpty || saving) return;
    setState(() { saving = true; error = null; });
    try {
      await widget.api.updateAlbum(album.id, {
        'title': title.text.trim(),
        'description': description.text.trim(),
        'published': published,
      });
      await _reload();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Album mis à jour.')));
    } catch (_) {
      if (mounted) setState(() => error = 'Impossible de modifier l’album.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _addPhotos() async {
    final remaining = maxPhotos - album.photos.length;
    if (remaining <= 0 || saving) return;
    final selected = await ImagePicker().pickMultiImage();
    if (selected.isEmpty) return;
    if (selected.length > remaining) {
      setState(() => error = 'Vous pouvez encore ajouter $remaining photo(s) à cet album.');
      return;
    }
    setState(() { saving = true; error = null; });
    try {
      for (final photo in selected) {
        final suffix = photo.name.toLowerCase().split('.').last;
        final contentType = switch (suffix) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => null,
        };
        final bytes = await photo.readAsBytes();
        if (contentType == null || bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
          throw const FormatException();
        }
        await widget.api.addAlbumPhotos(album.id, [
          MultipartFile.fromBytes(
            bytes,
            filename: photo.name,
            contentType: DioMediaType.parse(contentType),
          ),
        ]);
      }
      await _reload();
    } on FormatException {
      if (mounted) setState(() => error = 'Choisissez des images JPEG, PNG ou WebP de 10 Mo maximum.');
    } catch (_) {
      if (mounted) setState(() => error = 'Certaines photos n’ont pas pu être ajoutées. Actualisez avant de réessayer.');
      await _reload();
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _deletePhoto(AdminAlbumPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette photo ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.deleteAlbumPhoto(album.id, photo.id);
      await _reload();
    } catch (_) {
      if (mounted) setState(() => error = 'Impossible de supprimer cette photo.');
    }
  }

  Future<void> _setCover(AdminAlbumPhoto photo) async {
    try {
      await widget.api.setAlbumCover(album.id, photo.id);
      await _reload();
    } catch (_) {
      if (mounted) setState(() => error = 'Impossible de changer la couverture.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Modifier l’album')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (error != null) Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(error!, style: const TextStyle(color: Colors.red)),
        ),
        TextField(
          controller: title,
          decoration: const InputDecoration(labelText: 'Titre', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: description,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder()),
        ),
        SwitchListTile(
          title: const Text('Visible par les membres'),
          value: published,
          onChanged: saving ? null : (value) => setState(() => published = value),
        ),
        FilledButton.icon(
          onPressed: saving ? null : _saveDetails,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Enregistrer les informations'),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: Text('${album.photos.length}/$maxPhotos photos', style: Theme.of(context).textTheme.titleMedium)),
            FilledButton.tonalIcon(
              onPressed: saving || album.photos.length >= maxPhotos ? null : _addPhotos,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(saving ? 'Envoi…' : 'Ajouter'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text('Vous pouvez encore ajouter ${maxPhotos - album.photos.length} photo(s). 10 Mo maximum par photo.'),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: album.photos.length,
          itemBuilder: (context, index) {
            final photo = album.photos[index];
            final isCover = photo.id == album.coverPhotoId;
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(photo.url, fit: BoxFit.cover),
                  Positioned(
                    left: 6,
                    top: 6,
                    child: FilledButton.tonalIcon(
                      onPressed: isCover ? null : () => _setCover(photo),
                      icon: Icon(isCover ? Icons.star : Icons.star_border, size: 17),
                      label: Text(isCover ? 'Couverture' : 'Choisir'),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: IconButton.filled(
                      tooltip: 'Supprimer la photo',
                      onPressed: () => _deletePhoto(photo),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    ),
  );
}
