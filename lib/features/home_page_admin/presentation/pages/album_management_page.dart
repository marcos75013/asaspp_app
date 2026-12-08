import 'package:flutter/material.dart';

import '../../data/admin_album.dart';
import '../../data/admin_api.dart';
import '../widgets/admin_access_guard.dart';
import 'admin_page_frame.dart';
import 'create_album_form.dart';

class AlbumManagementPage extends StatefulWidget {
  const AlbumManagementPage({super.key, required this.api});

  final AdminApi api;

  @override
  State<AlbumManagementPage> createState() => _AlbumManagementPageState();
}

class _AlbumManagementPageState extends State<AlbumManagementPage> {
  late Future<List<AdminAlbum>> _albums = widget.api.listAlbums();

  Future<void> _open([AdminAlbum? album]) async {
    await AdminAccessGuard.openPage(
      context,
      CreateAlbumForm(api: widget.api, album: album),
    );
    if (mounted) setState(() => _albums = widget.api.listAlbums());
  }

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    body: FutureBuilder<List<AdminAlbum>>(
      future: _albums,
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const AdminFormTitle('Gérer les', 'albums photo'),
          FilledButton.icon(
            onPressed: _open,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Créer un album'),
          ),
          const SizedBox(height: 16),
          if (snapshot.connectionState != ConnectionState.done)
            const Text(
              'Chargement des albums…',
              semanticsLabel: 'Chargement des albums',
            )
          else if (snapshot.hasError) ...[
            const AdminFormError('Impossible de charger les albums.'),
            TextButton(
              onPressed: () =>
                  setState(() => _albums = widget.api.listAlbums()),
              child: const Text('Réessayer'),
            ),
          ] else if (snapshot.data!.isEmpty)
            const Text('Aucun album pour le moment.')
          else
            for (final album in snapshot.data!)
              Card(
                child: ListTile(
                  title: Text(album.title),
                  subtitle: Text(
                    '${album.photos.length} photo(s) · ${album.published ? 'Publié' : 'Brouillon'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(album),
                ),
              ),
        ],
      ),
    ),
  );
}
