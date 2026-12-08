import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_destinations.dart';
import 'academy_game_frame.dart';

class AcademyReviewsPage extends StatefulWidget {
  const AcademyReviewsPage({super.key, required this.clubId, this.api});
  final int clubId;
  final AcademyGameApi? api;
  @override
  State<AcademyReviewsPage> createState() => _AcademyReviewsPageState();
}

class _AcademyReviewsPageState extends State<AcademyReviewsPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  List<Json> rows = [];
  bool busy = true, failed = false, changedClub = false;
  int request = 0;
  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_changed);
    _load();
  }

  void _changed() => setState(() {
    changedClub = true;
    rows = [];
    request++;
  });
  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_changed);
    super.dispose();
  }

  Future<void> _load() async {
    if (changedClub) return;
    final id = ++request;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await api.reviews();
      if (mounted && id == request && !changedClub) {
        setState(() => rows = result);
      }
    } catch (_) {
      if (mounted && id == request) setState(() => failed = true);
    } finally {
      if (mounted && id == request) setState(() => busy = false);
    }
  }

  Future<void> _open(Json row) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await api.startReview(row['gameId'], row['exerciseId']);
      if (!mounted || changedClub) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => academyDestinations[row['gameId']]!(
            widget.clubId,
            exerciseId: row['exerciseId'],
            api: api,
          ),
        ),
      );
      if (mounted && !changedClub) await _load();
    } catch (_) {
      if (mounted && !changedClub) {
        setState(() => failed = true);
        await _load();
        if (mounted) setState(() => failed = true);
      }
    } finally {
      if (mounted && !changedClub) setState(() => busy = false);
    }
  }

  Future<void> _pause(Json row) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await api.pauseReview(row['gameId'], row['exerciseId']);
      if (mounted && !changedClub) await _load();
    } catch (_) {
      if (mounted && !changedClub) setState(() => failed = true);
    } finally {
      if (mounted && !changedClub) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AcademyGameFrame(
    title: 'Mes révisions',
    actions: [
      IconButton(
        tooltip: 'Actualiser',
        onPressed: busy || changedClub ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
    ],
    builder: _content,
  );

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    if (changedClub) {
      return const Center(
        child: Text('Le club actif a changé. Reviens à ton accueil.'),
      );
    }
    final available = rows.where(
      (row) => academyDestinations.containsKey(row['gameId']),
    );
    final active = available.where((row) => row['active'] == true).firstOrNull;
    final due = available
        .where((row) => row['active'] != true && row['due'] == true)
        .toList();
    final planned = available
        .where((row) => row['active'] != true && row['due'] != true)
        .toList();
    final nextDate = planned.isEmpty
        ? null
        : _date(planned.first['dueAt'] as String?);
    return ListView(
      padding: PulseTheme.pagePadding,
      children: [
        if (busy)
          const LinearProgressIndicator(
            semanticsLabel: 'Chargement des révisions',
          ),
        if (failed)
          OutlinedButton(
            onPressed: busy ? null : _load,
            child: const Text('Révisions indisponibles · Réessayer'),
          ),
        if (!failed || rows.isNotEmpty) ...[
          _ReviewOverview(
            due: due.length,
            active: active != null,
            nextDate: nextDate,
            hasReviews: available.isNotEmpty,
            busy: busy && rows.isEmpty,
          ),
          const SizedBox(height: 20),
          if (!busy && !failed && available.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tes premières révisions apparaîtront après un exercice joué.',
                    ),
                    if (Navigator.of(context).canPop()) ...[
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.explore_outlined),
                        label: const Text('Choisir une activité'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (active != null) ...[
            Text(
              'Ta révision en cours est conservée.',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _ReviewCard(
              row: active,
              status: 'En cours',
              icon: Icons.play_circle_outline,
              action: 'Reprendre',
              onOpen: busy ? null : () => _open(active),
              onPause: busy ? null : () => _pause(active),
            ),
          ],
          if (due.isNotEmpty) ...[
            Text('À revoir aujourd’hui', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            if (active != null) ...[
              const Text(
                'Termine ou mets en pause la révision en cours pour en ouvrir une autre.',
              ),
              const SizedBox(height: 8),
            ],
            for (final row in due)
              _ReviewCard(
                row: row,
                status: 'Disponible',
                icon: Icons.replay_rounded,
                action: active == null ? 'Réviser' : null,
                onOpen: !busy && active == null ? () => _open(row) : null,
              ),
          ],
          if (planned.isNotEmpty) ...[
            Text('Tes prochaines échéances', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final row in planned)
              _ReviewCard(
                row: row,
                status:
                    'Prévue le ${_date(row['dueAt'] as String?) ?? 'jour indiqué par ton club'}',
                icon: Icons.event_outlined,
              ),
          ],
          const SizedBox(height: 12),
          const AcademyGameLesson(
            title: 'Comment sont choisies les dates ?',
            paragraphs: [
              'Tu retrouves l’exercice déjà joué, au bon endroit dans le jeu. Une erreur le reprogramme pour le lendemain. Après une réussite, les échéances s’espacent à 3, 7 puis 14 jours.',
              'Pour réviser une immersion, valide d’abord son plan de plongée.',
            ],
          ),
        ],
      ],
    );
  }

  String? _date(String? value) {
    final date = value == null ? null : DateTime.tryParse(value)?.toLocal();
    if (date == null) return null;
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }
}

class _ReviewOverview extends StatelessWidget {
  const _ReviewOverview({
    required this.due,
    required this.active,
    required this.nextDate,
    required this.hasReviews,
    required this.busy,
  });

  final int due;
  final bool active;
  final String? nextDate;
  final bool hasReviews;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final title = busy
        ? 'Ton programme de révision'
        : active
        ? 'Reprends là où tu en étais'
        : due > 0
        ? '$due ${due == 1 ? 'exercice à revoir' : 'exercices à revoir'}'
        : hasReviews
        ? 'Tu es à jour'
        : 'Prépare ta première révision';
    final subtitle = busy
        ? 'Chargement des échéances…'
        : due == 0 && !active && nextDate != null
        ? 'Prochaine révision le $nextDate.'
        : 'Rejoue les mêmes exercices à intervalles réguliers pour mieux retenir.';
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xff102b40), Color(0xff155c61)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.event_repeat_rounded,
              color: Color(0xff83f0dd),
              size: 34,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(subtitle, style: const TextStyle(color: Color(0xffd8f6f1))),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.row,
    required this.status,
    required this.icon,
    this.action,
    this.onOpen,
    this.onPause,
  });

  final Json row;
  final String status;
  final IconData icon;
  final String? action;
  final VoidCallback? onOpen;
  final VoidCallback? onPause;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompt = row['prompt'];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 8,
            ),
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: Icon(icon),
            ),
            title: Text(row['title'], style: theme.textTheme.titleMedium),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (prompt is String &&
                    prompt.isNotEmpty &&
                    prompt != row['title'])
                  Text(prompt),
                const SizedBox(height: 4),
                Text(
                  status,
                  style: TextStyle(
                    color: onOpen == null
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            onTap: onOpen,
            trailing: onPause == null
                ? null
                : IconButton(
                    tooltip: 'Remettre cette révision en attente',
                    onPressed: onPause,
                    icon: const Icon(Icons.pause_circle_outline),
                  ),
          ),
          if (action != null && onOpen != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: FilledButton.icon(
                onPressed: onOpen,
                icon: Icon(icon),
                label: Text(action!),
              ),
            ),
        ],
      ),
    );
  }
}
