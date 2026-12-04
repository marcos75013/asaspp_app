import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/api_config.dart';
import '../../data/admin_album.dart';
import '../../data/admin_api.dart';
import 'admin_page_frame.dart';

typedef _SelectedPhoto = ({XFile file, int size, String type});

class CreateAlbumForm extends StatefulWidget {
  const CreateAlbumForm({super.key, this.api, this.album, this.pickPhotos});

  final AdminApi? api;
  final AdminAlbum? album;
  final Future<List<XFile>> Function()? pickPhotos;

  @override
  State<CreateAlbumForm> createState() => _CreateAlbumFormState();
}

class _CreateAlbumFormState extends State<CreateAlbumForm> {
  static const _selectionLimit = 50;
  static const _albumLimit = 100;
  static const _maxPhotoBytes = 10 * 1024 * 1024;
  static const _batchBytes = 19 * 1024 * 1024;

  late final _api = widget.api ?? AdminApi();
  late final _title = TextEditingController(text: widget.album?.title);
  late final _description = TextEditingController(
    text: widget.album?.description,
  );
  late final _category = TextEditingController(text: widget.album?.category);
  late bool _published = widget.album?.published ?? true;
  late DateTime? _date = DateTime.tryParse(widget.album?.outingDate ?? '');
  late int? _albumId = widget.album?.id;
  late int? _cover = widget.album?.coverPhotoId;
  late List<AdminAlbumPhoto> _saved = widget.album?.photos ?? [];
  List<_SelectedPhoto> _pending = [];
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _progress;
  String? _error;

  int get _available => (_albumLimit - _saved.length).clamp(0, _selectionLimit);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _category.dispose();
    super.dispose();
  }

  String? _photoType(XFile file) {
    final mime = file.mimeType;
    if (const {'image/jpeg', 'image/png', 'image/webp'}.contains(mime)) {
      return mime;
    }
    return switch (file.name.toLowerCase().split('.').last) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => null,
    };
  }

  Future<void>
  _choose() => _run(null, 'Impossible de choisir les photos.', () async {
    final selection =
        await (widget.pickPhotos?.call() ??
            ImagePicker().pickMultiImage(
              limit: _available > 1 ? _available : null,
            ));
    if (!mounted || selection.isEmpty) return;
    if (selection.length > _available) {
      setState(
        () => _error = 'Choisis au maximum $_available photos pour cet envoi.',
      );
      return;
    }
    setState(() => _progress = 'Vérification des photos…');
    final pending = <_SelectedPhoto>[];
    for (final file in selection) {
      final size = await file.length();
      final type = _photoType(file);
      if (type == null || size == 0 || size > _maxPhotoBytes) {
        if (mounted) {
          setState(
            () => _error =
                'Choisis des photos JPG, PNG ou WebP de 10 Mio maximum chacune.',
          );
        }
        return;
      }
      pending.add((file: file, size: size, type: type));
    }
    if (mounted) setState(() => _pending = pending);
  });

  Iterable<List<_SelectedPhoto>> _batches() sync* {
    var batch = <_SelectedPhoto>[];
    var bytes = 0;
    for (final photo in _pending) {
      if (bytes + photo.size > _batchBytes) {
        yield batch;
        batch = [];
        bytes = 0;
      }
      batch.add(photo);
      bytes += photo.size;
    }
    if (batch.isNotEmpty) yield batch;
  }

  void _applyAlbum(AdminAlbum album) {
    _saved = album.photos;
    _cover = album.coverPhotoId;
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    await _run(
      'Enregistrement…',
      'Enregistrement incomplet. Vérifie les photos restantes et réessaie.',
      () async {
        final date = _date;
        final fields = <String, dynamic>{
          'title': _title.text.trim(),
          'description': _description.text.trim(),
          'category': _category.text.trim(),
          'published': _published,
          if (date != null)
            'outingDate': date.toIso8601String().split('T').first,
        };
        final creating = _albumId == null;
        final hasUploads = _pending.isNotEmpty;
        final id = _albumId ??= await _api.createAlbum({
          ...fields,
          if (hasUploads) 'published': false,
        });
        final batches = _batches().toList();
        final total = _pending.length;
        for (final batch in batches) {
          if (!mounted) return;
          setState(
            () => _progress =
                'Envoi des photos · ${total - _pending.length}/$total',
          );
          final album = await _api.addAlbumPhotos(id, [
            for (final photo in batch)
              MultipartFile.fromStream(
                () => photo.file.openRead(),
                photo.size,
                filename: photo.file.name,
                contentType: DioMediaType.parse(photo.type),
              ),
          ]);
          if (!mounted) return;
          setState(() {
            _applyAlbum(album);
            _pending = _pending.sublist(batch.length);
          });
        }
        if (!creating || (hasUploads && _published)) {
          await _api.updateAlbum(id, fields);
        }
        if (mounted) _finish('Album enregistré.');
      },
    );
  }

  Future<bool> _confirm(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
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
      ) ??
      false;

  Future<void> _deletePhoto(AdminAlbumPhoto photo) async {
    if (!await _confirm('Supprimer cette photo ?', photo.name) || !mounted) {
      return;
    }
    await _run(
      'Suppression…',
      'Impossible de supprimer cette photo.',
      () async {
        await _api.deleteAlbumPhoto(_albumId!, photo.id);
        if (mounted) {
          setState(() {
            _saved = _saved.where((item) => item.id != photo.id).toList();
            if (_cover == photo.id) _cover = null;
          });
        }
      },
    );
  }

  Future<void> _setCover(AdminAlbumPhoto photo) => _run(
    'Mise à jour de la couverture…',
    'Impossible de changer la couverture.',
    () async {
      final album = await _api.setAlbumCover(_albumId!, photo.id);
      if (mounted) setState(() => _applyAlbum(album));
    },
  );

  Future<void> _deleteAlbum() async {
    if (!await _confirm(
          'Supprimer cet album ?',
          'Toutes les photos de cet album seront supprimées.',
        ) ||
        !mounted) {
      return;
    }
    await _run('Suppression…', 'Impossible de supprimer cet album.', () async {
      await _api.deleteAlbum(_albumId!);
      if (mounted) _finish('Album supprimé.');
    });
  }

  Future<void> _run(
    String? progress,
    String failure,
    Future<void> Function() task,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _progress = progress;
    });
    try {
      await task();
    } catch (_) {
      if (mounted) setState(() => _error = failure);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  void _finish(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    Navigator.pop(context);
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (selected != null && mounted) setState(() => _date = selected);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AdminPageFrame(
      body: Form(
        key: _form,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AdminFormTitle(
                      widget.album == null ? 'Créer un' : 'Modifier',
                      'album',
                    ),
                    TextFormField(
                      controller: _title,
                      enabled: !_busy,
                      decoration: const InputDecoration(
                        labelText: 'Titre',
                        prefixIcon: Icon(Icons.title),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Le titre est obligatoire.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _description,
                      enabled: !_busy,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _category,
                      enabled: !_busy,
                      maxLength: 80,
                      decoration: const InputDecoration(labelText: 'Catégorie'),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Date de la sortie'),
                      subtitle: Text(
                        _date == null
                            ? 'Facultative'
                            : MaterialLocalizations.of(
                                context,
                              ).formatCompactDate(_date!),
                      ),
                      leading: const Icon(Icons.calendar_today_outlined),
                      onTap: _busy ? null : _chooseDate,
                      trailing: _date == null
                          ? null
                          : IconButton(
                              tooltip: 'Effacer la date',
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _date = null),
                              icon: const Icon(Icons.close),
                            ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Visible par les membres'),
                      value: _published,
                      onChanged: _busy
                          ? null
                          : (value) => setState(() => _published = value),
                    ),
                    const SizedBox(height: 12),
                    Text('${_saved.length}/$_albumLimit photos dans l’album'),
                    const Text(
                      '50 photos maximum par sélection · 10 Mio par photo.',
                    ),
                    const SizedBox(height: 8),
                    if (_error case final error?) AdminFormError(error),
                    OutlinedButton.icon(
                      onPressed: _busy || _available == 0 ? null : _choose,
                      icon: const Icon(Icons.add_photo_alternate),
                      label: Text(
                        _pending.isEmpty
                            ? 'Choisir des photos'
                            : '${_pending.length} photo(s) à envoyer',
                      ),
                    ),
                    if (_pending.isNotEmpty)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _pending = []),
                        child: const Text('Effacer la sélection'),
                      ),
                    if (_progress case final progress?)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(progress),
                        ),
                      ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: const Text('Enregistrer'),
                    ),
                    const SizedBox(height: 16),
                    if (_saved.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text('Photos de l’album'),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 144,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: _saved.length,
                itemBuilder: (_, index) => _photoTile(_saved[index]),
              ),
            ),
            if (_albumId != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                sliver: SliverToBoxAdapter(
                  child: TextButton.icon(
                    onPressed: _busy ? null : _deleteAlbum,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Supprimer l’album'),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _photoTile(AdminAlbumPhoto photo) {
    final colors = Theme.of(context).colorScheme;
    final thumbnail = photo.thumbnailUrl;
    final isCover =
        _cover == photo.id || (_cover == null && photo == _saved.first);
    const placeholder = Center(child: Icon(Icons.image_outlined));
    return Card(
      key: ValueKey(photo.id),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (thumbnail == null)
            placeholder
          else
            Image.network(
              const ApiConfig().resolveUrl(thumbnail),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              frameBuilder: (_, child, frame, synchronous) =>
                  synchronous || frame != null ? child : placeholder,
              errorBuilder: (_, _, _) => placeholder,
            ),
          Material(
            type: MaterialType.transparency,
            child: Tooltip(
              message: 'Voir la photo ${photo.name}',
              child: InkWell(onTap: () => _previewPhoto(photo)),
            ),
          ),
          if (isCover)
            PositionedDirectional(
              start: 5,
              end: 5,
              bottom: 5,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.surface,
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    child: Text(
                      'Couverture',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Material(
              color: colors.surface,
              borderRadius: const BorderRadiusDirectional.only(
                bottomStart: Radius.circular(14),
              ),
              child: PopupMenuButton<String>(
                enabled: !_busy,
                tooltip: 'Gérer ${photo.name}',
                onSelected: (action) =>
                    action == 'cover' ? _setCover(photo) : _deletePhoto(photo),
                itemBuilder: (_) => [
                  if (photo.id != _cover)
                    const PopupMenuItem(
                      value: 'cover',
                      child: Text('Définir en couverture'),
                    ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Supprimer la photo'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _previewPhoto(AdminAlbumPhoto photo) {
    final preview = photo.previewUrl;
    const unavailable = Center(
      child: Text('Impossible d’afficher cette photo.'),
    );
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Aperçu de la photo'),
        content: SizedBox(
          width: 540,
          height: MediaQuery.sizeOf(context).height * 0.52,
          child: preview == null
              ? unavailable
              : Image.network(
                  const ApiConfig().resolveUrl(preview),
                  fit: BoxFit.contain,
                  frameBuilder: (_, child, frame, synchronous) =>
                      synchronous || frame != null
                      ? child
                      : const Center(child: Text('Chargement de la photo…')),
                  errorBuilder: (_, _, _) => unavailable,
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }
}
