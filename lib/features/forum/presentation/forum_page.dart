import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/pulse_theme.dart';
import '../../../core/widgets/member_avatar.dart';
import '../../../core/widgets/pulse_chat.dart';
import '../../../core/widgets/pulse_gradient_heading.dart';
import '../../../core/widgets/pulse_page_header.dart';
import '../../context/data/models/association_role.dart';
import '../../context/data/models/mobile_association_model.dart';
import '../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../notifications/presentation/pages/club_alerts_pages.dart';
import '../data/forum_repository.dart';
import 'topic_photos.dart';
import 'forum_reports_page.dart';

part 'forum_forms.dart';
part 'forum_topic_page.dart';
part 'forum_widgets.dart';

typedef _Club = ({
  MobileAssociationModel association,
  ClubAlertsCubit? alerts,
  ForumRepository repository,
});
Future<T?> _push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

class ForumPage extends StatelessWidget {
  final MobileAssociationModel association;
  final ClubAlertsCubit? alerts;
  final ForumRepository? repository;
  const ForumPage({
    super.key,
    required this.association,
    this.alerts,
    this.repository,
  });

  @override
  Widget build(BuildContext context) => _ForumHome(
    key: ValueKey(association.associationId),
    association: association,
    alerts: alerts,
    repository: repository,
  );
}

class _ForumHome extends StatefulWidget {
  final MobileAssociationModel association;
  final ClubAlertsCubit? alerts;
  final ForumRepository? repository;
  const _ForumHome({
    super.key,
    required this.association,
    this.alerts,
    this.repository,
  });
  @override
  State<_ForumHome> createState() => _ForumHomeState();
}

class _ForumHomeState extends State<_ForumHome> {
  late final _Club club = (
    association: widget.association,
    alerts: widget.alerts,
    repository:
        widget.repository ?? ForumRepository(widget.association.associationId),
  );
  late Future<List<ForumSpace>> spaces = club.repository.spaces();
  String query = '';
  Timer? debounce;
  int revision = 0;
  void reload() => setState(() {
    spaces = club.repository.spaces();
    revision++;
  });
  void search(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted && query != value.trim()) {
        setState(() => query = value.trim());
      }
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _TalkScreen(
    club: club,
    title: 'On en',
    accent: 'parle ?',
    subtitle: 'Les meilleures idées commencent par une conversation.',
    children: [
      TextField(
        maxLength: 150,
        onChanged: search,
        decoration: const InputDecoration(
          hintText: 'Rechercher une discussion…',
          prefixIcon: Icon(Icons.search),
          counterText: '',
        ),
      ),
      const SizedBox(height: 14),
      const _Banner(
        title: 'À toi la parole !',
        subtitle: 'Partage tes idées et tes questions.',
      ),
      const SizedBox(height: 20),
      FutureBuilder<List<ForumSpace>>(
        future: spaces,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _Loading();
          }
          if (snapshot.hasError) return _Retry(onRetry: reload);
          final entries = snapshot.requireData;
          final writable = entries.where((space) => space.canPost).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (query.isEmpty) ...[
                Row(
                  children: [
                    const Expanded(child: _Section('Espaces de discussion')),
                    Text(
                      '${entries.length} forum${entries.length > 1 ? 's' : ''}',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (entries.isEmpty)
                  const Text('Aucun espace de discussion pour le moment.'),
                for (final space in entries)
                  _SpaceTile(
                    space: space,
                    onTap: () async {
                      await _push<void>(
                        context,
                        _SpacePage(club: club, space: space),
                      );
                      if (mounted) reload();
                    },
                  ),
              ] else ...[
                const _Section('Résultats de recherche'),
                _TopicFeed(
                  key: ValueKey((query, revision)),
                  club: club,
                  query: query,
                  spaces: entries,
                  onReturn: reload,
                ),
              ],
              if (writable.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Action(
                  label: '+ Lancer une discussion',
                  onPressed: () async {
                    final topic = await _push<ForumTopic>(
                      context,
                      _NewTopic(club: club, spaces: writable),
                    );
                    if (!context.mounted || topic == null) return;
                    final space = entries
                        .where((e) => e.id == topic.forumId)
                        .firstOrNull;
                    await _push<void>(
                      context,
                      _TopicPage(club: club, topicId: topic.id, space: space),
                    );
                    if (mounted) reload();
                  },
                ),
              ],
              if (club.association.role == AssociationRole.admin) ...[
                const SizedBox(height: 8),
                _Action(
                  label: '+ Créer un forum',
                  secondary: true,
                  onPressed: () async {
                    final space = await _push<ForumSpace>(
                      context,
                      _NewSpace(club: club),
                    );
                    if (mounted && space != null) reload();
                  },
                ),
                TextButton.icon(
                  onPressed: () => _push<void>(
                    context,
                    ForumReportsPage(
                      association: club.association,
                      alerts: club.alerts,
                      repository: club.repository,
                    ),
                  ),
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Signalements'),
                ),
              ],
            ],
          );
        },
      ),
    ],
  );
}

class _SpacePage extends StatefulWidget {
  final _Club club;
  final ForumSpace space;
  const _SpacePage({required this.club, required this.space});
  @override
  State<_SpacePage> createState() => _SpacePageState();
}

class _SpacePageState extends State<_SpacePage> {
  String filter = 'recent';
  int revision = 0;
  @override
  Widget build(BuildContext context) {
    final space = widget.space;
    final words = space.name.split(' ');
    return _TalkScreen(
      club: widget.club,
      title: words.take(words.length - 1).join(' '),
      accent: words.last,
      subtitle: space.description,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final option in const {
              'recent': 'Récents',
              'unanswered': 'Sans réponse',
              'popular': 'Populaires',
            }.entries)
              ChoiceChip(
                label: Text(option.value),
                showCheckmark: false,
                selected: filter == option.key,
                onSelected: (_) => setState(() => filter = option.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _TopicFeed(
          key: ValueKey((filter, revision)),
          club: widget.club,
          forumId: space.id,
          filter: filter,
          spaces: [space],
          onReturn: () => setState(() => revision++),
        ),
        if (space.canPost) ...[
          const SizedBox(height: 12),
          _Action(
            label: '+ Nouveau sujet',
            onPressed: () async {
              final topic = await _push<ForumTopic>(
                context,
                _NewTopic(club: widget.club, spaces: [space]),
              );
              if (!context.mounted || topic == null) return;
              await _push<void>(
                context,
                _TopicPage(club: widget.club, topicId: topic.id, space: space),
              );
              if (mounted) setState(() => revision++);
            },
          ),
        ],
      ],
    );
  }
}

class _TopicFeed extends StatelessWidget {
  final _Club club;
  final int? forumId;
  final String query, filter;
  final List<ForumSpace> spaces;
  final VoidCallback onReturn;
  const _TopicFeed({
    super.key,
    required this.club,
    required this.spaces,
    required this.onReturn,
    this.forumId,
    this.query = '',
    this.filter = 'recent',
  });
  @override
  Widget build(BuildContext context) => _PageList<ForumTopic>(
    load: (page) => club.repository.topics(
      forumId: forumId,
      page: page,
      query: query,
      filter: filter,
    ),
    empty: query.isNotEmpty
        ? 'Aucune discussion ne correspond à ta recherche.'
        : 'Aucune discussion pour le moment.',
    tile: (topic) => Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () async {
          await _push<void>(
            context,
            _TopicPage(
              club: club,
              topicId: topic.id,
              space: spaces.where((s) => s.id == topic.forumId).firstOrNull,
            ),
          );
          if (context.mounted) onReturn();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Author(post: topic),
              const SizedBox(height: 10),
              if (topic.pinned || topic.closed)
                Text(
                  [
                    if (topic.pinned) 'Épinglé',
                    if (topic.closed) 'Fermé',
                  ].join(' · '),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              Text(
                topic.title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(topic.body, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(Icons.forum_outlined, size: 16),
                  const SizedBox(width: 5),
                  Text(
                    _responses(topic.replyCount),
                    style: TextStyle(
                      color: PulseTheme.headingGradient(
                        Theme.of(context).brightness,
                      ).colors.first,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String _responses(int n) => '$n réponse${n > 1 ? 's' : ''}';
