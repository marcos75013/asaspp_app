import 'package:flutter/material.dart';

import '../../../../core/widgets/pulse_page_header.dart';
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

class _EventDiscussionPageState extends State<EventDiscussionPage> {
  final _scroll = ScrollController();
  final _body = TextEditingController();
  final _messages = <Map<String, dynamic>>[];
  int? _nextBefore;
  bool _busy = false;
  bool _loaded = false;
  String? _error;
  String get _path => '/api/events/${widget.eventId}/discussion';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _fetch({int? before}) async {
    final result = await widget.apiClient.dio.get<Map<String, dynamic>>(
      _path,
      queryParameters: {if (before != null) 'before': before},
    );
    final page = result.data!;
    final messages = (page['messages'] as List).cast<Map<String, dynamic>>();
    if (!mounted) return;
    setState(() {
      if (before == null) _messages.clear();
      final ids = _messages.map((message) => message['id']).toSet();
      _messages.addAll(messages.where((message) => ids.add(message['id'])));
      _nextBefore = (page['nextBefore'] as num?)?.toInt();
      _loaded = true;
    });
  }

  Future<void> _run(Future<void> Function() action, String error) async {
    if (_busy) return;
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

  Future<void> _load({int? before}) => _run(
    () => _fetch(before: before),
    'Impossible de charger la discussion.',
  );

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
                              final date = _localDate(msg);
                              final older = index + 1 < _messages.length
                                  ? _localDate(_messages[index + 1])
                                  : null;
                              return Column(
                                children: [
                                  if (date != null &&
                                      !DateUtils.isSameDay(date, older))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: Text(
                                        _dayLabel(date),
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  _MessageBubble(
                                    message: msg,
                                    date: date,
                                    onDelete: _busy ? null : () => _delete(msg),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(top: BorderSide(color: colors.outlineVariant)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _body,
                        enabled: !_busy,
                        maxLength: 2000,
                        minLines: 1,
                        maxLines: 4,
                        buildCounter:
                            (
                              context, {
                              required currentLength,
                              required isFocused,
                              maxLength,
                            }) => currentLength < 1900
                            ? null
                            : Text('$currentLength/$maxLength'),
                        decoration: InputDecoration(
                          hintText: 'Écrire un message…',
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: colors.outlineVariant,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: colors.outlineVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _body,
                      builder: (context, value, _) {
                        final enabled = !_busy && value.text.trim().isNotEmpty;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: enabled ? PulseTheme.gradient : null,
                            color: enabled
                                ? null
                                : theme.scaffoldBackgroundColor,
                          ),
                          child: IconButton(
                            tooltip: 'Publier',
                            onPressed: enabled ? _send : null,
                            icon: const Icon(Icons.arrow_upward_rounded),
                            color: Colors.white,
                            disabledColor: colors.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  DateTime? _localDate(Map<String, dynamic> message) =>
      DateTime.tryParse(message['createdAt'] as String? ?? '')?.toLocal();

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    if (DateUtils.isSameDay(date, now)) return 'Aujourd’hui';
    if (DateUtils.isSameDay(date, DateTime(now.year, now.month, now.day - 1))) {
      return 'Hier';
    }
    const months = [
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.date,
    required this.onDelete,
  });
  final Map<String, dynamic> message;
  final DateTime? date;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final own = message['own'] == true;
    final time = date;
    const corner = Radius.circular(18);
    const tail = Radius.circular(4);
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
        ),
        decoration: BoxDecoration(
          color: own ? colors.primaryContainer : colors.surface,
          border: Border.all(
            color: own
                ? colors.primary.withValues(alpha: .32)
                : colors.outlineVariant,
          ),
          borderRadius: BorderRadius.only(
            topLeft: corner,
            topRight: corner,
            bottomLeft: own ? corner : tail,
            bottomRight: own ? tail : corner,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(13, 9, 12, 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!own)
              Text(
                message['author'] as String? ?? 'Membre',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            Text(
              message['body'] as String,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: own ? colors.onPrimaryContainer : colors.onSurface,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (time != null)
                  Text(
                    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: own
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                    ),
                  ),
                if (message['canDelete'] == true)
                  IconButton(
                    tooltip: 'Retirer le message',
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                    iconSize: 15,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
