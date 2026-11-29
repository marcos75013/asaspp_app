import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/auth_storage.dart';

class TopicPhotoPicker extends StatefulWidget {
  const TopicPhotoPicker({super.key, required this.onChanged, this.onBusy});
  final ValueChanged<List<String>> onChanged;
  final ValueChanged<bool>? onBusy;

  @override
  State<TopicPhotoPicker> createState() => _TopicPhotoPickerState();
}

class _TopicPhotoPickerState extends State<TopicPhotoPicker> {
  final photos = <Uint8List>[];
  bool busy = false;
  String? error;

  void notifyChanges() => widget.onChanged(photos.map(base64Encode).toList());

  Future<void> add() async {
    if (busy || photos.length >= 3) return;
    setState(() {
      busy = true;
      error = null;
    });
    widget.onBusy?.call(true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 78,
      );
      if (picked == null || !mounted) return;
      if (await picked.length() > 1024 * 1024) {
        throw const FormatException('La photo dépasse 1 Mio.');
      }
      final bytes = await picked.readAsBytes();
      final jpeg =
          bytes.length >= 3 &&
          bytes[0] == 255 &&
          bytes[1] == 216 &&
          bytes[2] == 255;
      final png =
          bytes.length >= 8 &&
          bytes[0] == 137 &&
          bytes[1] == 80 &&
          bytes[2] == 78 &&
          bytes[3] == 71;
      if (!jpeg && !png) {
        throw const FormatException('Choisis une photo JPEG ou PNG.');
      }
      if (!mounted) return;
      setState(() => photos.add(bytes));
      notifyChanges();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message
              : 'Impossible d’ajouter la photo.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
        widget.onBusy?.call(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        child: ListTile(
          leading: const Icon(Icons.add_a_photo_outlined),
          title: const Text('Ajouter des photos'),
          subtitle: Text(
            photos.isEmpty
                ? 'Facultatif · 3 photos maximum'
                : '${photos.length} / 3 photos',
          ),
          trailing: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(),
                )
              : const Icon(Icons.chevron_right),
          onTap: busy || photos.length >= 3 ? null : add,
        ),
      ),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      Wrap(
        spacing: 8,
        children: [
          for (final photo in photos)
            Stack(
              alignment: Alignment.topRight,
              children: [
                Image.memory(
                  photo,
                  width: 86,
                  height: 86,
                  fit: BoxFit.cover,
                  cacheWidth: 180,
                ),
                IconButton.filled(
                  tooltip: 'Retirer la photo',
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: busy
                      ? null
                      : () {
                          setState(() => photos.remove(photo));
                          notifyChanges();
                        },
                ),
              ],
            ),
        ],
      ),
    ],
  );
}

class TopicPhotoGallery extends StatefulWidget {
  const TopicPhotoGallery({
    super.key,
    required this.topicId,
    required this.associationId,
  });
  final int topicId, associationId;
  @override
  State<TopicPhotoGallery> createState() => _TopicPhotoGalleryState();
}

class _TopicPhotoGalleryState extends State<TopicPhotoGallery> {
  late final client = ApiClient(AuthStorage());
  late Future<List<Uint8List>> photos = load();
  Future<List<Uint8List>> load() async {
    final response = await client.dio.get<List<dynamic>>(
      '/api/talk/topics/${widget.topicId}/photos',
      options: Options(
        headers: {'X-Association-Id': '${widget.associationId}'},
      ),
    );
    return response.data!.cast<String>().map(base64Decode).toList();
  }

  @override
  void didUpdateWidget(TopicPhotoGallery old) {
    super.didUpdateWidget(old);
    if (old.associationId != widget.associationId ||
        old.topicId != widget.topicId) {
      photos = load();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Uint8List>>(
    future: photos,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(() => photos = load()),
          child: const Text('Recharger les photos'),
        );
      }
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final photo in snapshot.data!)
            InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => Dialog.fullscreen(
                  child: Scaffold(
                    appBar: AppBar(title: const Text('Photo de la discussion')),
                    body: Center(
                      child: InteractiveViewer(child: Image.memory(photo)),
                    ),
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  photo,
                  width: 94,
                  height: 94,
                  fit: BoxFit.cover,
                  cacheWidth: 220,
                  semanticLabel: 'Ouvrir la photo',
                ),
              ),
            ),
        ],
      );
    },
  );
}
