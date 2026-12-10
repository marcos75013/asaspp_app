import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/widgets/pulse_page_header.dart';
import '../../context/data/models/association_role.dart';
import '../../context/data/models/mobile_association_model.dart';
import '../../context/data/services/mobile_context_api_service.dart';
import '../data/football_api.dart';
import 'football_tracking_page.dart';
import 'football_widgets.dart';

class FootballPage extends StatefulWidget {
  const FootballPage({
    super.key,
    this.matchId,
    this.coach = false,
    this.client,
    this.storage,
  });

  static const path = '/football';
  final int? matchId;
  final bool coach;
  final ApiClient? client;
  final AuthStorage? storage;

  @override
  State<FootballPage> createState() => _FootballPageState();
}

class _FootballPageState extends State<FootballPage>
    with WidgetsBindingObserver {
  late final _storage = widget.storage ?? AuthStorage();
  late final _client = widget.client ?? ApiClient(_storage);
  MobileAssociationModel? _club;
  FootballApi? _api;
  String? _error;
  bool _loading = true;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_clubChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadClub());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AuthStorage.associationChanges.removeListener(_clubChanged);
    _api?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_loadClub());
  }

  void _clubChanged() {
    setState(() {
      _club = null;
      _loading = true;
      _api?.dispose();
      _api = null;
    });
    unawaited(_loadClub());
    if (widget.matchId != null) {
      // A detail ID is scoped to the club that opened it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(FootballPage.path);
      });
    }
  }

  Future<void> _loadClub() async {
    final request = ++_revision;
    try {
      final id = await _storage.getActiveAssociationId();
      final club = id == null
          ? null
          : (await MobileContextApiService(_client).getContext()).associations
                .where((club) => club.associationId == id)
                .firstOrNull;
      if (!mounted || request != _revision) return;
      final allowed =
          club != null &&
          club.modules.contains('FOOTBALL') &&
          (!widget.coach || club.role.canTrackFootball);
      setState(() {
        _loading = false;
        _error = allowed ? null : 'Football est indisponible pour ce club.';
        if (!allowed || _club?.associationId != club.associationId) {
          _api?.dispose();
          _api = allowed ? FootballApi(_client, club.associationId) : null;
        }
        _club = allowed ? club : null;
      });
    } catch (error) {
      if (!mounted || request != _revision) return;
      setState(() {
        _api?.dispose();
        _api = null;
        _club = null;
        _loading = false;
        _error = footballErrorMessage(error);
      });
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.matchId == null ? '/home' : FootballPage.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final club = _club;
    final api = _api;
    final matchId = widget.matchId;
    return Scaffold(
      appBar: PulsePageHeader(
        title: 'Football',
        associationName: club?.associationName,
        logoUrl: club?.logoUrl,
        leading: PulseHeaderAction(
          tooltip: 'Retour',
          onPressed: _back,
          icon: const BackButtonIcon(),
        ),
      ),
      body: SafeArea(
        child: switch ((api, club, matchId, widget.coach)) {
          (final api?, final club?, null, _) => _FootballLists(
            key: ValueKey(club.associationId),
            api: api,
            canTrack: club.role.canTrackFootball,
            onForbidden: _loadClub,
          ),
          (final api?, final club?, final id?, true) => FootballTrackingPage(
            key: ValueKey((club.associationId, id)),
            api: api,
            matchId: id,
            clubName: club.associationName,
            onForbidden: _loadClub,
          ),
          (final api?, final club?, final id?, false) => _ConvocationPage(
            key: ValueKey((club.associationId, id)),
            api: api,
            matchId: id,
            onForbidden: _loadClub,
            onUnavailable: _back,
          ),
          _ when _loading => const Center(child: CircularProgressIndicator()),
          _ => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? 'Football est indisponible.'),
                TextButton(
                  onPressed: _loadClub,
                  child: const Text('Actualiser'),
                ),
              ],
            ),
          ),
        },
      ),
    );
  }
}

class _FootballLists extends StatefulWidget {
  const _FootballLists({
    super.key,
    required this.api,
    required this.canTrack,
    required this.onForbidden,
  });

  final FootballApi api;
  final bool canTrack;
  final VoidCallback onForbidden;

  @override
  State<_FootballLists> createState() => _FootballListsState();
}

class _FootballListsState extends State<_FootballLists>
    with WidgetsBindingObserver {
  late Future<List<FootballConvocation>> _convocations;
  Future<List<FootballMatch>>? _matches;
  bool _coach = false;
  bool? _wasCurrent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _convocations = _load(widget.api.convocations);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && _wasCurrent == false) unawaited(_refresh());
    _wasCurrent = current;
  }

  @override
  void didUpdateWidget(covariant _FootballLists oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.canTrack) {
      _coach = false;
      _matches = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<T> _load<T>(Future<T> Function() fetch) async {
    try {
      return await fetch();
    } catch (error) {
      if (mounted && footballErrorStatus(error) == 403) widget.onForbidden();
      rethrow;
    }
  }

  Future<void> _refresh() async {
    final convocations = _load(widget.api.convocations);
    final matches = _coach ? _load(widget.api.matches) : null;
    setState(() {
      _convocations = convocations;
      _matches = matches;
    });
    // Both futures report their error in the corresponding list.
    await Future.wait<void>([
      convocations.then<void>((_) {}, onError: (Object _) {}),
      if (matches != null) matches.then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text('Football', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          if (widget.canTrack) ...[
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Convocations')),
                ButtonSegment(value: true, label: Text('Suivi des matchs')),
              ],
              selected: {_coach},
              onSelectionChanged: (value) => setState(() {
                _coach = value.single;
                if (_coach) _matches ??= _load(widget.api.matches);
              }),
            ),
            const SizedBox(height: 16),
          ],
          if (_coach)
            FutureBuilder<List<FootballMatch>>(
              future: _matches,
              builder: (context, snapshot) => _footballList(
                context,
                snapshot,
                'Aucun match pour ce club.',
                (match) => Card(
                  child: ListTile(
                    title: Text('Contre ${match.opponent}'),
                    subtitle: Text(footballDate(match.kickoff)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/football/matches/${match.id}'),
                  ),
                ),
              ),
            )
          else
            FutureBuilder<List<FootballConvocation>>(
              future: _convocations,
              builder: (context, snapshot) {
                final pending = snapshot.data
                    ?.where((item) => item.response == FootballResponse.pending)
                    .length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mes convocations'),
                      trailing: pending == null || pending == 0
                          ? null
                          : Chip(label: Text('$pending en attente')),
                    ),
                    _footballList(
                      context,
                      snapshot,
                      'Aucune convocation à venir.',
                      (item) => Card(
                        child: ListTile(
                          title: Text('Contre ${item.opponent}'),
                          subtitle: Text(
                            '${footballDate(item.kickoff)}\n${item.response.label}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(
                            '/football/convocations/${item.matchId}',
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _footballList<T>(
    BuildContext context,
    AsyncSnapshot<List<T>> snapshot,
    String empty,
    Widget Function(T) tile,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return FootballError(
        message: footballErrorMessage(snapshot.error!),
        retry: _refresh,
      );
    }
    final items = snapshot.data ?? [];
    return items.isEmpty
        ? Text(empty)
        : Column(children: items.map(tile).toList());
  }
}

class _ConvocationPage extends StatefulWidget {
  const _ConvocationPage({
    super.key,
    required this.api,
    required this.matchId,
    required this.onForbidden,
    required this.onUnavailable,
  });

  final FootballApi api;
  final int matchId;
  final VoidCallback onForbidden, onUnavailable;

  @override
  State<_ConvocationPage> createState() => _ConvocationPageState();
}

class _ConvocationPageState extends State<_ConvocationPage>
    with WidgetsBindingObserver {
  FootballConvocation? _convocation;
  String? _error;
  bool _busy = false;
  Timer? _kickoff;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    _kickoff?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh([FootballResponse? response]) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final item = response == null
          ? await widget.api.convocation(widget.matchId)
          : await widget.api.respond(widget.matchId, response);
      if (!mounted) return;
      setState(() => _convocation = item);
      _kickoff?.cancel();
      final untilKickoff = item.kickoff.difference(DateTime.now());
      if (untilKickoff > Duration.zero) {
        _kickoff = Timer(untilKickoff, _refresh);
      }
    } catch (error) {
      if (!mounted) return;
      switch (footballErrorStatus(error)) {
        case 404:
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cette convocation n’est plus disponible.'),
            ),
          );
          widget.onUnavailable();
          return;
        case 403:
          widget.onForbidden();
      }
      setState(() => _error = footballErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _convocation;
    if (item == null) {
      return _error == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: FootballError(message: _error!, retry: _refresh),
            );
    }
    final canReply = !_busy && DateTime.now().isBefore(item.kickoff);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Contre ${item.opponent}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text('${item.club} · ${item.team}'),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Coup d’envoi'),
                subtitle: Text(footballDate(item.kickoff)),
              ),
              ListTile(
                title: const Text('Rendez-vous'),
                subtitle: Text(footballDate(item.meetingAt)),
              ),
              ListTile(
                title: const Text('Adresse'),
                subtitle: Text(item.location),
              ),
              if (item.meetingPoint?.trim().isNotEmpty ?? false)
                ListTile(
                  title: const Text('Point de rendez-vous'),
                  subtitle: Text(item.meetingPoint!),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Semantics(liveRegion: true, child: Text(item.response.label)),
        if (_error != null) FootballError(message: _error!, retry: _refresh),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: canReply && item.response != FootballResponse.accepted
              ? () => _refresh(FootballResponse.accepted)
              : null,
          child: const Text('Je serai présent'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: canReply && item.response != FootballResponse.declined
              ? () => _refresh(FootballResponse.declined)
              : null,
          child: const Text('Je suis indisponible'),
        ),
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }
}
