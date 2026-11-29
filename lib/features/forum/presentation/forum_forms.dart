part of 'forum_page.dart';

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? 'Ce champ est obligatoire.' : null;

class _NewTopic extends StatefulWidget {
  final _Club club;
  final List<ForumSpace> spaces;
  const _NewTopic({required this.club, required this.spaces});
  @override
  State<_NewTopic> createState() => _NewTopicState();
}

class _NewTopicState extends State<_NewTopic> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(), body = TextEditingController();
  late ForumSpace space = widget.spaces.first;
  bool saving = false, preparingPhotos = false;
  List<String> photos = [];
  String? error;
  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving || preparingPhotos || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final result = await widget.club.repository.createTopic(
        space.id,
        title.text.trim(),
        body.text.trim(),
        photos,
      );
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Impossible de publier la discussion. Réessaie.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _TalkScreen(
    club: widget.club,
    busy: saving,
    title: 'Nouvelle',
    accent: 'discussion',
    subtitle: 'Pose une question ou partage une idée.',
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<ForumSpace>(
              initialValue: space,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Choisir un forum'),
              items: [
                for (final f in widget.spaces)
                  DropdownMenuItem(
                    value: f,
                    child: Text(f.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: saving
                  ? null
                  : (f) {
                      if (f != null) setState(() => space = f);
                    },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: title,
              enabled: !saving,
              maxLength: 150,
              validator: _required,
              decoration: const InputDecoration(
                labelText: 'Titre de la discussion',
                hintText: 'De quoi veux-tu parler ?',
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: body,
              enabled: !saving,
              maxLength: 4000,
              minLines: 3,
              maxLines: 8,
              validator: _required,
              decoration: const InputDecoration(
                labelText: 'Ton message',
                hintText: 'Raconte-nous…',
              ),
            ),
            const SizedBox(height: 8),
            IgnorePointer(
              ignoring: saving,
              child: TopicPhotoPicker(
                onChanged: (value) {
                  photos = value;
                },
                onBusy: (value) {
                  if (mounted) setState(() => preparingPhotos = value);
                },
              ),
            ),
            Card(
              margin: const EdgeInsets.symmetric(vertical: 12),
              child: ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('Visibilité'),
                subtitle: Text(
                  space.visibility == 'ADMINS'
                      ? 'Administrateurs de ton association'
                      : 'Membres de ton association',
                ),
              ),
            ),
            if (error != null) _FormError(error!),
            _Action(
              label: saving ? 'Publication…' : 'Publier ma discussion',
              onPressed: saving || preparingPhotos ? null : save,
            ),
          ],
        ),
      ),
    ],
  );
}

class _NewSpace extends StatefulWidget {
  final _Club club;
  const _NewSpace({required this.club});
  @override
  State<_NewSpace> createState() => _NewSpaceState();
}

class _NewSpaceState extends State<_NewSpace> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), description = TextEditingController();
  String color = 'teal',
      icon = 'chat',
      visibility = 'MEMBERS',
      publishing = 'MEMBERS';
  bool saving = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final result = await widget.club.repository.createSpace(
        name: name.text.trim(),
        description: description.text.trim(),
        color: color,
        icon: icon,
        visibility: visibility,
        publishing: visibility == 'ADMINS' ? 'ADMINS' : publishing,
      );
      if (mounted) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Impossible de créer le forum. Réessaie.';
        });
      }
    }
  }

  Widget audience({
    required String label,
    required String value,
    required ValueChanged<String>? changed,
  }) => DropdownButtonFormField<String>(
    key: ValueKey((label, value)),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: const [
      DropdownMenuItem(value: 'MEMBERS', child: Text('Tous les membres')),
      DropdownMenuItem(value: 'ADMINS', child: Text('Administrateurs')),
    ],
    onChanged: saving || changed == null
        ? null
        : (v) {
            if (v != null) changed(v);
          },
  );
  @override
  Widget build(BuildContext context) => _TalkScreen(
    club: widget.club,
    busy: saving,
    eyebrow: 'ADMINISTRATION · TALK',
    title: 'Créer un',
    accent: 'forum',
    subtitle: 'Un nouvel espace pour échanger.',
    children: [
      Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: name,
              maxLength: 100,
              enabled: !saving,
              validator: _required,
              decoration: const InputDecoration(
                labelText: 'Nom du forum',
                hintText: 'Ex. Voyages & sorties',
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: description,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              enabled: !saving,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'De quoi parlera-t-on ici ?',
              ),
            ),
            const SizedBox(height: 8),
            const _Section('Personnaliser l’espace'),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Couleur'),
                    Wrap(
                      children: [
                        for (final entry in _colorLabels.entries)
                          IconButton(
                            tooltip: entry.value,
                            isSelected: color == entry.key,
                            icon: Icon(
                              Icons.circle,
                              color: _accent(context, entry.key),
                            ),
                            selectedIcon: Icon(
                              Icons.check_circle,
                              color: _accent(context, entry.key),
                            ),
                            onPressed: saving
                                ? null
                                : () => setState(() => color = entry.key),
                          ),
                      ],
                    ),
                    const Text('Icône'),
                    Wrap(
                      children: [
                        for (final entry in _icons.entries)
                          IconButton(
                            tooltip: _iconLabels[entry.key],
                            isSelected: icon == entry.key,
                            style: IconButton.styleFrom(
                              backgroundColor: icon == entry.key
                                  ? _accent(
                                      context,
                                      color,
                                    ).withValues(alpha: .2)
                                  : null,
                            ),
                            icon: Icon(
                              entry.value,
                              color: _accent(context, color),
                            ),
                            onPressed: saving
                                ? null
                                : () => setState(() => icon = entry.key),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            audience(
              label: 'Visibilité',
              value: visibility,
              changed: (v) => setState(() => visibility = v),
            ),
            const SizedBox(height: 16),
            audience(
              label: 'Qui peut publier ?',
              value: visibility == 'ADMINS' ? 'ADMINS' : publishing,
              changed: visibility == 'ADMINS'
                  ? null
                  : (v) => setState(() => publishing = v),
            ),
            const SizedBox(height: 16),
            if (error != null) _FormError(error!),
            _Action(
              label: saving ? 'Création…' : 'Créer mon forum',
              onPressed: saving ? null : save,
            ),
          ],
        ),
      ),
    ],
  );
}

class _FormError extends StatelessWidget {
  final String text;
  const _FormError(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
