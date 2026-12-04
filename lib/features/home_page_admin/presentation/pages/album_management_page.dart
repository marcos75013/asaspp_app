import 'package:flutter/material.dart';

import '../../data/admin_album.dart';
import '../../data/admin_api.dart';
import 'create_album_form.dart';
import 'edit_album_page.dart';

class AlbumManagementPage extends StatefulWidget {
  final AdminApi? api;

  const AlbumManagementPage({super.key, this.api});

  @override
  State<AlbumManagementPage> createState() => _AlbumManagementPageState();
}

class _AlbumManagementPageState extends State<AlbumManagementPage> {
  late final AdminApi api = widget.api ?? AdminApi();
  List<AdminAlbum> albums = const [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final result = await api.listAlbums();
      if (mounted) {
        setState(() {
          albums = result.map(AdminAlbum.fromJson).toList();
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'Impossible de charger les albums.';
        });
      }
    }
  }

  Future<void> _create() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => CreateAlbumForm(api: api)));
    await _load();
  }

  Future<void> _edit(AdminAlbum album) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditAlbumPage(album: album, api: api),
      ),
    );
    await _load();
  }

  Future<void> _delete(AdminAlbum album) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer l’album ?'),
        content: Text(
          '« ${album.title} » et toutes ses photos seront supprimés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await api.deleteAlbum(album.id);
      await _load();
    } catch (_) {
      if (mounted) setState(() => error = 'Impossible de supprimer cet album.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Albums photos')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _create,
      icon: const Icon(Icons.add),
      label: const Text('Nouvel album'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: loading
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: const [
                LinearProgressIndicator(minHeight: 3),
                SizedBox(height: 12),
                Center(child: Text('Chargement des albums…')),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Chaque album peut contenir jusqu’à 50 photos. Vous pouvez les ajouter en une seule sélection.',
                    ),
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (albums.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: Center(child: Text('Aucun album pour le moment.')),
                  ),
                for (final album in albums)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    margin: const EdgeInsets.only(bottom: 14),
                    child: InkWell(
                      onTap: () => _edit(album),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 112,
                            height: 112,
                            child: album.coverPhoto == null
                                ? const ColoredBox(
                                    color: Color(0xffeaf4ff),
                                    child: Icon(
                                      Icons.photo_library_outlined,
                                      size: 40,
                                    ),
                                  )
                                : Image.network(
                                    album.coverPhoto!.url,
                                    fit: BoxFit.cover,
                                  ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    album.title,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${album.photos.length}/50 photos · ${album.published ? 'Publié' : 'Brouillon'}',
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => _edit(album),
                                        icon: const Icon(Icons.edit_outlined),
                                        label: const Text('Gérer'),
                                      ),
                                      IconButton(
                                        tooltip: 'Supprimer l’album',
                                        onPressed: () => _delete(album),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );
}
