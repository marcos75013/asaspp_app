part of 'forum_page.dart';

class ForumTopicPage extends StatelessWidget {
  final int topicId;
  final MobileAssociationModel association;
  final ClubAlertsCubit? alerts;
  final ForumRepository? repository;
  const ForumTopicPage({
    super.key,
    required this.topicId,
    required this.association,
    this.alerts,
    this.repository,
  });
  @override
  Widget build(BuildContext context) => _TopicPage(
    key: ValueKey((association.associationId, topicId)),
    topicId: topicId,
    club: (
      association: association,
      alerts: alerts,
      repository: repository ?? ForumRepository(association.associationId),
    ),
  );
}

class _TopicPage extends StatefulWidget {
  final _Club club;
  final int topicId;
  final ForumSpace? space;
  const _TopicPage({
    super.key,
    required this.club,
    required this.topicId,
    this.space,
  });
  @override
  State<_TopicPage> createState() => _TopicPageState();
}

enum _PostAction { edit, delete, pin, close, report }

class _TopicPageState extends State<_TopicPage> {
  late final repo = widget.club.repository;
  late Future<ForumTopic> future = repo.topic(widget.topicId);
  final input = TextEditingController();
  bool busy = false;
  int revision = 0;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void reload() {
    setState(() {
      future = repo.topic(widget.topicId);
      revision++;
    });
  }

  Future<void> mutate(Future<void> Function() operation) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await operation();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Action impossible. Réessaie.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void reply() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    mutate(() async {
      await repo.respond(widget.topicId, text);
      if (!mounted) return;
      input.clear();
      reload();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Réponse publiée.')));
    });
  }

  Future<void> act(
    _PostAction action,
    ForumTopic topic, {
    ForumPost? reply,
  }) async {
    final post = reply ?? topic;
    final replyId = reply?.id;
    switch (action) {
      case _PostAction.edit:
        final result = await showDialog<({String? title, String body})>(
          context: context,
          builder: (_) => _PostDialog(
            title: 'Modifier ${reply == null ? 'la discussion' : 'la réponse'}',
            initialTitle: reply == null ? topic.title : null,
            initialBody: post.body,
          ),
        );
        if (!mounted || result == null) return;
        await mutate(() async {
          await repo.edit(
            topic.id,
            replyId: replyId,
            title: result.title,
            body: result.body,
          );
          if (mounted) reload();
        });
      case _PostAction.delete:
        final yes = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(
              reply == null
                  ? 'Supprimer cette discussion ?'
                  : 'Supprimer cette réponse ?',
            ),
            content: reply == null
                ? const Text(
                    'Les réponses de cette discussion seront également supprimées.',
                  )
                : null,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Supprimer'),
              ),
            ],
          ),
        );
        if (!mounted || yes != true) return;
        await mutate(() async {
          await repo.remove(topic.id, replyId: replyId);
          if (!mounted) return;
          if (reply == null) {
            Navigator.pop(context);
          } else {
            reload();
          }
        });
      case _PostAction.report:
        final result = await showDialog<({String? title, String body})>(
          context: context,
          builder: (_) => const _PostDialog(
            title: 'Signaler à la modération',
            initialBody: '',
            report: true,
          ),
        );
        if (!mounted || result == null) return;
        await mutate(() async {
          await repo.report(topic.id, result.body, replyId: replyId);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Signalement transmis.')),
            );
          }
        });
      case _PostAction.pin:
      case _PostAction.close:
        await mutate(() async {
          final updated = await repo.moderate(
            topic.id,
            pinned: action == _PostAction.pin ? !topic.pinned : null,
            closed: action == _PostAction.close ? !topic.closed : null,
          );
          if (mounted) setState(() => future = Future.value(updated));
        });
    }
  }

  Widget postCard(ForumTopic topic, {ForumPost? reply}) {
    final post = reply ?? topic;
    final options = <_PostAction, String>{
      if (post.canEdit) _PostAction.edit: 'Modifier',
      if (post.canDelete) _PostAction.delete: 'Supprimer',
      if (topic.canModerate && reply == null)
        _PostAction.pin: topic.pinned ? 'Désépingler' : 'Épingler',
      if (topic.canModerate && reply == null)
        _PostAction.close: topic.closed ? 'Rouvrir' : 'Fermer',
      if (!post.own) _PostAction.report: 'Signaler',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _Author(post: post)),
                if (options.isNotEmpty)
                  PopupMenuButton<_PostAction>(
                    tooltip: 'Actions',
                    enabled: !busy,
                    onSelected: (action) => act(action, topic, reply: reply),
                    itemBuilder: (_) => [
                      for (final item in options.entries)
                        PopupMenuItem(value: item.key, child: Text(item.value)),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(post.body),
            if (reply == null) ...[
              if (topic.photoCount > 0)
                TopicPhotoGallery(
                  topicId: topic.id,
                  associationId: widget.club.association.associationId,
                ),
              const SizedBox(height: 14),
              _Action(
                label: topic.following ? 'Ne plus suivre' : 'Suivre',
                secondary: true,
                onPressed: busy
                    ? null
                    : () => mutate(() async {
                        final updated = await repo.follow(
                          topic.id,
                          !topic.following,
                        );
                        if (mounted) {
                          setState(() => future = Future.value(updated));
                        }
                      }),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ForumTopic>(
    future: future,
    builder: (context, snap) {
      if (!snap.hasData || snap.hasError) {
        return _TalkScreen(
          club: widget.club,
          title: 'Discussion',
          children: [
            if (snap.hasError) _Retry(onRetry: reload) else const _Loading(),
          ],
        );
      }
      final topic = snap.requireData;
      return _TalkScreen(
        club: widget.club,
        title: topic.title,
        eyebrow: widget.space?.name.toUpperCase() ?? 'MULTIASSO TALK',
        children: [
          postCard(topic),
          const SizedBox(height: 14),
          _Section(_responses(topic.replyCount)),
          const SizedBox(height: 8),
          _PageList<ForumPost>(
            key: ValueKey(revision),
            load: (page) => repo.replies(topic.id, page),
            empty: 'Aucune réponse pour le moment.',
            tile: (p) => postCard(topic, reply: p),
          ),
          const SizedBox(height: 14),
          if (topic.closed)
            const Text('Cette discussion est fermée.')
          else if (topic.canPost) ...[
            const _Section('Ta réponse'),
            const SizedBox(height: 8),
            TextField(
              controller: input,
              enabled: !busy,
              minLines: 2,
              maxLines: 6,
              maxLength: 4000,
              decoration: const InputDecoration(hintText: 'Écris ta réponse…'),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: input,
              builder: (_, value, _) => _Action(
                label: 'Envoyer',
                onPressed: busy || value.text.trim().isEmpty ? null : reply,
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _PostDialog extends StatefulWidget {
  final String title, initialBody;
  final String? initialTitle;
  final bool report;
  const _PostDialog({
    required this.title,
    required this.initialBody,
    this.initialTitle,
    this.report = false,
  });
  @override
  State<_PostDialog> createState() => _PostDialogState();
}

class _PostDialogState extends State<_PostDialog> {
  late final title = TextEditingController(text: widget.initialTitle),
      body = TextEditingController(text: widget.initialBody);
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.initialTitle != null)
              TextFormField(
                controller: title,
                maxLength: 150,
                validator: _required,
                decoration: const InputDecoration(labelText: 'Titre'),
              ),
            TextFormField(
              controller: body,
              maxLength: widget.report ? 500 : 4000,
              minLines: 2,
              maxLines: 6,
              validator: _required,
              decoration: InputDecoration(
                labelText: widget.report ? 'Motif' : 'Message',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, (
              title: widget.initialTitle == null ? null : title.text.trim(),
              body: body.text.trim(),
            ));
          }
        },
        child: Text(widget.report ? 'Signaler' : 'Enregistrer'),
      ),
    ],
  );
}
