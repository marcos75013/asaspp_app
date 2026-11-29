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

class _TopicPageState extends State<_TopicPage> with WidgetsBindingObserver {
  late final repo = widget.club.repository;
  ForumTopic? current;
  final pages = <int, List<ForumPost>>{};
  final scroll = ScrollController();
  Timer? timer;
  bool syncing = false, loadingOlder = false, failed = false, unseen = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    startTimer();
    refresh();
  }

  void startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      startTimer();
      if (ModalRoute.of(context)?.isCurrent == true) refresh();
    } else {
      timer?.cancel();
    }
  }

  Future<void> refresh({bool force = false}) async {
    if (!force && (busy || syncing || loadingOlder)) return;
    final request = ++generation;
    syncing = true;
    try {
      final topic = await repo.topic(widget.topicId);
      if (!mounted || generation != request) return;
      final lastPage = topic.replyCount == 0
          ? 0
          : (topic.replyCount - 1) ~/ ForumRepository.pageSize;
      final firstPage = pages.isEmpty
          ? (lastPage - 1).clamp(0, lastPage)
          : pages.keys.first.clamp(0, lastPage);
      final start = force || current?.replyCount != topic.replyCount
          ? firstPage
          : lastPage;
      final updated = <int, List<ForumPost>>{};
      for (var page = start; page <= lastPage; page++) {
        updated[page] = await repo.replies(topic.id, page);
        if (!mounted || generation != request) return;
      }
      final oldLast = pages.isEmpty ? null : pages.values.last.lastOrNull?.id;
      final newLast = updated[lastPage]?.lastOrNull?.id;
      final added =
          current != null &&
          newLast != null &&
          (oldLast == null || newLast > oldLast);
      final atBottom = scroll.hasClients && scroll.position.extentAfter < 70;
      setState(() {
        pages.removeWhere((page, _) => page > lastPage);
        pages.addAll(updated);
        current = topic;
        failed = false;
        if (added) unseen = !atBottom;
      });
      if (added && atBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scroll.hasClients) {
            scroll.jumpTo(scroll.position.maxScrollExtent);
          }
        });
      }
    } catch (_) {
      if (mounted && generation == request && current == null) {
        setState(() => failed = true);
      }
    } finally {
      if (generation == request) syncing = false;
    }
  }

  Future<void> earlier() async {
    if (loadingOlder || pages.isEmpty || pages.keys.first == 0) return;
    final request = ++generation;
    syncing = false;
    final page = pages.keys.first - 1;
    setState(() => loadingOlder = true);
    try {
      final previous = await repo.replies(widget.topicId, page);
      if (!mounted || request != generation) return;
      setState(() {
        final existing = Map.of(pages);
        pages
          ..clear()
          ..[page] = previous
          ..addAll(existing);
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible de charger les réponses précédentes.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => loadingOlder = false);
    }
  }

  final input = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    scroll.dispose();
    input.dispose();
    super.dispose();
  }

  void reload() {
    refresh(force: true);
  }

  Future<void> mutate(Future<void> Function() operation) async {
    if (busy) return;
    generation++;
    syncing = false;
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
          if (mounted) setState(() => current = updated);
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
    final menu = PopupMenuButton<_PostAction>(
      tooltip: 'Actions',
      iconSize: reply == null ? 24 : 18,
      enabled: !busy,
      onSelected: (action) => act(action, topic, reply: reply),
      itemBuilder: (_) => [
        for (final item in options.entries)
          PopupMenuItem(value: item.key, child: Text(item.value)),
      ],
    );
    if (reply != null) {
      return SelectionArea(
        child: PulseChatBubble(
          own: reply.own,
          author: reply.author,
          authorAvatar: MemberAvatar(
            name: reply.author,
            url: reply.authorAvatarUrl,
            radius: 15,
          ),
          body: reply.body,
          date: reply.createdAt,
          action: options.isEmpty ? null : menu,
        ),
      );
    }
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
                if (options.isNotEmpty) menu,
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(post.body),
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
                        setState(() => current = updated);
                      }
                    }),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topic = current;
    if (topic == null) {
      return _TalkScreen(
        club: widget.club,
        title: 'Discussion',
        children: [if (failed) _Retry(onRetry: reload) else const _Loading()],
      );
    }
    final seen = <int>{};
    final replies = [
      for (final page in pages.values)
        for (final post in page)
          if (seen.add(post.id)) post,
    ];
    return _TalkScreen(
      club: widget.club,
      title: topic.title,
      scrollController: scroll,
      eyebrow: widget.space?.name.toUpperCase() ?? 'MULTIASSO TALK',
      footer: unseen || (topic.canPost && !topic.closed)
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (unseen)
                  TextButton.icon(
                    icon: const Icon(Icons.arrow_downward),
                    label: const Text('Nouvelles réponses'),
                    onPressed: () {
                      setState(() => unseen = false);
                      if (scroll.hasClients) {
                        scroll.jumpTo(scroll.position.maxScrollExtent);
                      }
                    },
                  ),
                if (topic.canPost && !topic.closed)
                  PulseChatComposer(
                    controller: input,
                    enabled: !busy,
                    limit: 4000,
                    hint: 'Écris ta réponse…',
                    sendLabel: 'Envoyer',
                    onSend: reply,
                  ),
              ],
            )
          : null,
      children: [
        postCard(topic),
        const SizedBox(height: 14),
        _Section(_responses(topic.replyCount)),
        const SizedBox(height: 8),
        if (pages.isNotEmpty && pages.keys.first > 0)
          TextButton(
            onPressed: loadingOlder || busy ? null : earlier,
            child: const Text('Réponses précédentes'),
          ),
        if (replies.isEmpty) const Text('Aucune réponse pour le moment.'),
        for (var i = 0; i < replies.length; i++) ...[
          if (i == 0 ||
              !DateUtils.isSameDay(
                replies[i - 1].createdAt,
                replies[i].createdAt,
              ))
            PulseChatDay(date: replies[i].createdAt),
          postCard(topic, reply: replies[i]),
        ],
        const SizedBox(height: 14),
        if (topic.closed) const Text('Cette discussion est fermée.'),
      ],
    );
  }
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
