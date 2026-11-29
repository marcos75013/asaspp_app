import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/widgets/pulse_page_header.dart';
import '../../../../core/widgets/pulse_chat.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/pulse_theme.dart';

class EventDiscussionPage extends StatefulWidget {
  final int eventId;
  final String title;
  final ApiClient apiClient;
  final String? associationName;
  final String? logoUrl;

  const EventDiscussionPage({
    super.key,
    required this.eventId,
    required this.title,
    required this.apiClient,
    this.associationName,
    this.logoUrl,
  });

  @override
  State<EventDiscussionPage> createState() => _EventDiscussionPageState();
}

class _EventDiscussionPageState extends State<EventDiscussionPage>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _polling = false;
  bool _newWhileReading = false;
  int _revision = 0;
  final _scroll = ScrollController();
  final _body = TextEditingController();
  final _messages = <Map<String, dynamic>>[];
  int? _nextBefore;
  bool _busy = false;
  bool _loaded = false;
  static const _loadError = 'Impossible de charger la discussion.';
  String? _error;
  String get _path => '/api/events/${widget.eventId}/discussion';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _scroll.dispose();
    _body.dispose();
    super.dispose();
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _poll());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _poll();
    } else {
      _timer?.cancel();
      _revision++;
    }
  }

  Future<({List<Map<String, dynamic>> messages, int? next})> _page(
    int? before,
  ) async {
    final result = await widget.apiClient.dio.get<Map<String, dynamic>>(
      _path,
      queryParameters: {if (before != null) 'before': before},
    );
    final page = result.data!;
    return (
      messages: (page['messages'] as List).cast<Map<String, dynamic>>(),
      next: (page['nextBefore'] as num?)?.toInt(),
    );
  }

  Future<void> _poll() async {
    if (_busy || _polling || ModalRoute.of(context)?.isCurrent == false) return;
    _polling = true;
    final revision = _revision;
    try {
      final newest = _messages.firstOrNull?['id'] as int?;
      final fresh = <Map<String, dynamic>>[];
      int? cursor;
      // Catch up across pages after a longer absence.
      do {
        final page = await _page(cursor);
        if (!mounted || revision != _revision) return;
        fresh.addAll(page.messages);
        cursor = page.next;
      } while (cursor != null && newest != null && cursor > newest);
      if (_scroll.hasClients &&
          _scroll.offset > 48 &&
          fresh.isNotEmpty &&
          newest != null &&
          (fresh.first['id'] as int) > newest) {
        if (!_newWhileReading) setState(() => _newWhileReading = true);
        return;
      }
      final older = cursor == null
          ? <Map<String, dynamic>>[]
          : _messages.where((m) => (m['id'] as int) < cursor!).toList();
      final next = older.isEmpty ? cursor : _nextBefore;
      final merged = [...fresh, ...older];
      final unchanged =
          merged.length == _messages.length &&
          Iterable<int>.generate(
            merged.length,
          ).every((i) => mapEquals(merged[i], _messages[i]));
      if (unchanged &&
          _loaded &&
          !_newWhileReading &&
          _error != _loadError &&
          next == _nextBefore) {
        return;
      }
      setState(() {
        _messages
          ..clear()
          ..addAll(merged);
        _nextBefore = next;
        _loaded = true;
        _newWhileReading = false;
        if (_error == _loadError) _error = null;
      });
    } catch (_) {
      // Keep the visible conversation and retry on the next tick.
    } finally {
      _polling = false;
    }
  }

  Future<void> _fetch({int? before}) async {
    final page = await _page(before);
    final messages = page.messages;
    if (!mounted) return;
    setState(() {
      if (before == null) _messages.clear();
      final ids = _messages.map((message) => message['id']).toSet();
      _messages.addAll(messages.where((message) => ids.add(message['id'])));
      _nextBefore = page.next;
      _loaded = true;
    });
  }

  Future<void> _run(Future<void> Function() action, String error) async {
    if (_busy) return;
    _revision++;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load({int? before}) =>
      _run(() => _fetch(before: before), _loadError);

  Future<void> _send() async {
    final body = _body.text.trim();
    if (body.isEmpty || body.length > 2000) return;
    await _run(() async {
      final result = await widget.apiClient.dio.post<Map<String, dynamic>>(
        _path,
        data: {'body': body},
      );
      if (!mounted) return;
      setState(() {
        _body.clear();
        final message = result.data!;
        _messages.removeWhere((item) => item['id'] == message['id']);
        _messages.insert(0, message);
      });
      if (_scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    }, 'Impossible de publier le message.');
  }

  Future<void> _delete(Map<String, dynamic> message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Retirer ce message ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Retirer'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _run(() async {
      await widget.apiClient.dio.delete<void>('$_path/${message['id']}');
      if (mounted) setState(() => _messages.remove(message));
    }, 'Impossible de retirer le message.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Discussion',
          associationName: widget.associationName,
          logoUrl: widget.logoUrl,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: 'Actualiser',
                onPressed: _busy ? null : () => _load(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: PulseTheme.gradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.forum_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DISCUSSION',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.primary,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            widget.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(_error!, style: TextStyle(color: colors.error)),
                ),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                          PulseTheme.purple.withValues(alpha: .06),
                          theme.scaffoldBackgroundColor,
                        ),
                        theme.scaffoldBackgroundColor,
                        Color.alphaBlend(
                          PulseTheme.blue.withValues(alpha: .04),
                          theme.scaffoldBackgroundColor,
                        ),
                      ],
                    ),
                  ),
                  child: _loaded && _messages.isEmpty
                      ? const Center(
                          child: Text('Aucun message pour cette date.'),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _load(),
                          child: ListView.builder(
                            controller: _scroll,
                            reverse: true,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                            itemCount:
                                _messages.length +
                                (_nextBefore != null ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == _messages.length) {
                                return Center(
                                  child: TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _load(before: _nextBefore),
                                    child: const Text('Messages précédents'),
                                  ),
                                );
                              }
                              final msg = _messages[index];
                              final author =
                                  msg['author'] as String? ?? 'Membre';
                              final date = _localDate(msg);
                              final older = index + 1 < _messages.length
                                  ? _localDate(_messages[index + 1])
                                  : null;
                              return Column(
                                children: [
                                  if (date != null &&
                                      !DateUtils.isSameDay(date, older))
                                    PulseChatDay(date: date),
                                  PulseChatBubble(
                                    own: msg['own'] == true,
                                    author: author,
                                    authorAvatar: MemberAvatar(
                                      name: author,
                                      url: msg['authorAvatarUrl'] as String?,
                                      radius: 15,
                                    ),
                                    body: msg['body'] as String,
                                    date: date,
                                    action: msg['canDelete'] == true
                                        ? IconButton(
                                            tooltip: 'Retirer le message',
                                            onPressed: _busy
                                                ? null
                                                : () => _delete(msg),
                                            visualDensity:
                                                VisualDensity.compact,
                                            iconSize: 15,
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                            ),
                                          )
                                        : null,
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                ),
              ),
              if (_newWhileReading)
                TextButton.icon(
                  icon: const Icon(Icons.arrow_downward),
                  label: const Text('Nouveaux messages'),
                  onPressed: () {
                    if (_scroll.hasClients) _scroll.jumpTo(0);
                    _poll();
                  },
                ),
              PulseChatComposer(
                controller: _body,
                enabled: !_busy,
                limit: 2000,
                onSend: _send,
                hint: 'Écrire un message…',
                sendLabel: 'Publier',
              ),
            ],
          ),
        ),
      ),
    );
  }

  DateTime? _localDate(Map<String, dynamic> message) =>
      DateTime.tryParse(message['createdAt'] as String? ?? '')?.toLocal();
}
