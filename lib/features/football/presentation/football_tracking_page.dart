import 'dart:async';

import 'package:flutter/material.dart';

import '../data/football_api.dart';
import 'football_widgets.dart';

class FootballTrackingPage extends StatefulWidget {
  const FootballTrackingPage({
    super.key,
    required this.api,
    required this.matchId,
    required this.clubName,
    required this.onForbidden,
  });

  final FootballApi api;
  final int matchId;
  final String clubName;
  final VoidCallback onForbidden;

  @override
  State<FootballTrackingPage> createState() => _FootballTrackingPageState();
}

class _FootballTrackingPageState extends State<FootballTrackingPage> {
  FootballMatch? _match;
  FootballTracking? _tracking;
  FootballEventDraft? _pendingEvent;
  String? _error;
  bool _busy = false;
  Timer? _kickoff;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _kickoff?.cancel();
    super.dispose();
  }

  Future<void> _refresh() => _run(() async {
    final match =
        _match ??
        (await widget.api.matches())
            .where((match) => match.id == widget.matchId)
            .firstOrNull;
    if (match == null) throw StateError('Match indisponible');
    final tracking = await widget.api.tracking(widget.matchId);
    if (!mounted) return tracking;
    _match = match;
    _kickoff?.cancel();
    final delay = match.kickoff.difference(DateTime.now());
    if (delay > Duration.zero) {
      _kickoff = Timer(delay, () {
        if (mounted) setState(() {});
      });
    }
    return tracking;
  });

  Future<void> _run(
    Future<FootballTracking> Function() operation, {
    FootballEventDraft? event,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await operation();
      if (!mounted) return;
      setState(() {
        _tracking = result;
        final pending = _pendingEvent;
        if (event != null ||
            result.status == FootballTrackingStatus.finished ||
            (pending != null &&
                result.events.any(
                  (item) => item.entryKey == pending.entryKey,
                ))) {
          _pendingEvent = null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      final status = footballErrorStatus(error);
      if (status == 403) widget.onForbidden();
      setState(() {
        if (event != null &&
            status != null &&
            status >= 400 &&
            status < 500 &&
            status != 408) {
          _pendingEvent = null;
        }
        _error = footballErrorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _record(FootballEventDraft event) async {
    _pendingEvent = event;
    await _run(() => widget.api.addEvent(widget.matchId, event), event: event);
  }

  Future<void> _newEvent(FootballEventType type) async {
    final event = await showDialog<FootballEventDraft>(
      context: context,
      builder: (context) =>
          _EventDialog(type: type, players: _tracking!.participants),
    );
    if (mounted && event != null) await _record(event);
  }

  Future<void> _confirm(String title, String action, VoidCallback run) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (mounted && accepted == true) run();
  }

  @override
  Widget build(BuildContext context) {
    final tracking = _tracking;
    final match = _match;
    if (tracking == null || match == null) {
      return _error == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: FootballError(message: _error!, retry: _refresh),
            );
    }
    final theme = Theme.of(context);
    final live = tracking.status == FootballTrackingStatus.inProgress;
    final pending = _pendingEvent;
    final canEdit = live && !_busy && pending == null;
    final kickoffReached = !DateTime.now().isBefore(match.kickoff);
    final canStart =
        !_busy && kickoffReached && tracking.participants.isNotEmpty;
    final names = {
      for (final player in tracking.participants) player.id: player.name,
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Contre ${match.opponent}', style: theme.textTheme.headlineMedium),
        Text(footballDate(match.kickoff)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(switch (tracking.status) {
                  FootballTrackingStatus.notStarted => 'Suivi à ouvrir',
                  FootballTrackingStatus.inProgress => 'Match en cours',
                  FootballTrackingStatus.finished => 'Match terminé',
                }),
                Semantics(
                  liveRegion: true,
                  label:
                      '${widget.clubName} ${tracking.goals}, ${match.opponent} ${tracking.opponentGoals}',
                  excludeSemantics: true,
                  child: Text(
                    '${tracking.goals} – ${tracking.opponentGoals}',
                    style: theme.textTheme.displaySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Actualiser'),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) FootballError(message: _error!),
        if (tracking.status == FootballTrackingStatus.notStarted) ...[
          if (!kickoffReached)
            const Text('Le suivi sera disponible au coup d’envoi.'),
          if (tracking.participants.isEmpty)
            const Text('Enregistre d’abord une composition dans ClubAdmin.'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: canStart
                ? () => _run(() => widget.api.start(widget.matchId))
                : null,
            child: const Text('Ouvrir le suivi'),
          ),
        ],
        if (live) ...[
          if (pending != null) ...[
            const Text('L’enregistrement de cet événement reste à confirmer.'),
            OutlinedButton(
              onPressed: _busy ? null : () => _record(pending),
              child: const Text('Renvoyer le même événement'),
            ),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in FootballEventType.values)
                OutlinedButton(
                  onPressed:
                      canEdit &&
                          (!type.requiresPlayer ||
                              tracking.participants.isNotEmpty)
                      ? () => _newEvent(type)
                      : null,
                  child: Text(type.label),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text('Joueurs retenus', style: theme.textTheme.titleLarge),
        Text(names.isEmpty ? 'Aucun joueur retenu.' : names.values.join(' · ')),
        const SizedBox(height: 16),
        Text('Journal', style: theme.textTheme.titleLarge),
        if (tracking.events.isEmpty) const Text('Aucun événement enregistré.'),
        for (final event in tracking.events)
          Card(
            child: ListTile(
              title: Text(
                [
                  if (event.minute != null) '${event.minute}′',
                  event.type.label,
                ].join(' · '),
              ),
              subtitle: _eventSubtitle(event, names),
              trailing: !live
                  ? null
                  : IconButton(
                      tooltip: 'Retirer ${event.type.label.toLowerCase()}',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: canEdit
                          ? () => _confirm(
                              'Retirer cet événement ?',
                              'Retirer',
                              () => _run(
                                () => widget.api.deleteEvent(
                                  widget.matchId,
                                  event.id,
                                ),
                              ),
                            )
                          : null,
                    ),
            ),
          ),
        if (live) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: canEdit
                ? () => _confirm(
                    'Clôturer le suivi de ce match ?',
                    'Clôturer',
                    () => _run(() => widget.api.finish(widget.matchId)),
                  )
                : null,
            child: const Text('Clôturer le suivi'),
          ),
        ],
      ],
    );
  }

  Widget? _eventSubtitle(FootballEvent event, Map<int, String> names) {
    final player = event.playerName ?? names[event.playerId];
    final assist = event.assistName ?? names[event.assistId];
    final details = [
      if (player != null) player,
      if (assist != null) 'Passe de $assist',
    ];
    return details.isEmpty ? null : Text(details.join(' · '));
  }
}

class _EventDialog extends StatefulWidget {
  const _EventDialog({required this.type, required this.players});
  final FootballEventType type;
  final List<FootballParticipant> players;

  @override
  State<_EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends State<_EventDialog> {
  final _form = GlobalKey<FormState>();
  final _minute = TextEditingController();
  int? _player, _assist;

  @override
  void dispose() {
    _minute.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      FootballEventDraft(
        type: widget.type,
        minute: int.tryParse(_minute.text.trim()),
        playerId: _player,
        assistId: _assist,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.type.label),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.type.requiresPlayer) ...[
              DropdownButtonFormField<int>(
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: widget.type == FootballEventType.goal
                      ? 'Buteur'
                      : 'Joueur',
                ),
                items: [
                  for (final player in widget.players)
                    DropdownMenuItem(
                      value: player.id,
                      child: Text(player.name),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _player = value;
                  if (_assist == value) _assist = null;
                }),
                validator: (value) =>
                    value == null ? 'Choisis un joueur.' : null,
              ),
              const SizedBox(height: 12),
            ],
            if (widget.type == FootballEventType.goal) ...[
              DropdownButtonFormField<int>(
                key: ValueKey(_player),
                initialValue: _assist ?? 0,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Passe décisive'),
                items: [
                  const DropdownMenuItem(value: 0, child: Text('Aucune')),
                  for (final player in widget.players)
                    if (player.id != _player)
                      DropdownMenuItem(
                        value: player.id,
                        child: Text(player.name),
                      ),
                ],
                onChanged: (value) => _assist = value == 0 ? null : value,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _minute,
              decoration: const InputDecoration(
                labelText: 'Minute (facultative)',
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.isEmpty) return null;
                final minute = int.tryParse(value.trim());
                return minute == null || minute < 1 || minute > 150
                    ? 'Entre une minute de 1 à 150.'
                    : null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _save, child: const Text('Enregistrer')),
      ],
    );
  }
}
