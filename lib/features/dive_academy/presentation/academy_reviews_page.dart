import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_destinations.dart';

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
  Widget build(BuildContext context) => Theme(
    data: PulseTheme.build(Theme.of(context).brightness),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Mes révisions'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: busy || changedClub ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: changedClub
                ? const Text('Le club actif a changé. Reviens à ton accueil.')
                : ListView(
                    padding: PulseTheme.pagePadding,
                    children: [
                      const Text(
                        'Un peu aujourd’hui, plus facile demain',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Révise les exercices déjà joués. Les échéances passent à 3, 7 puis 14 jours après une réussite. Une erreur ramène la révision au lendemain.',
                      ),
                      const SizedBox(height: 12),
                      if (busy) const LinearProgressIndicator(),
                      if (failed)
                        OutlinedButton(
                          onPressed: busy ? null : _load,
                          child: const Text(
                            'Révisions indisponibles · Réessayer',
                          ),
                        ),
                      if (!busy && !failed && rows.isEmpty)
                        const Text(
                          'Tes premières révisions apparaîtront après un exercice joué.',
                        ),
                      if (rows.any((r) => r['active'] == true))
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Ta révision en cours est conservée.'),
                        ),
                      for (final (index, row) in rows.indexed)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              row['active'] == true
                                  ? Icons.play_circle_outline
                                  : row['due'] == true
                                  ? Icons.event_available
                                  : Icons.schedule,
                            ),
                            title: Text(row['title']),
                            subtitle: Text(
                              '${row['prompt'] ?? ''}\nRévision ${index + 1} · ${row['active'] == true
                                  ? 'En cours'
                                  : row['due'] == true
                                  ? 'À revoir'
                                  : 'Prévue le ${_date(row['dueAt'])}'}',
                            ),
                            trailing: row['active'] == true
                                ? IconButton(
                                    onPressed: busy ? null : () => _pause(row),
                                    tooltip:
                                        'Remettre cette révision en attente',
                                    icon: const Icon(
                                      Icons.pause_circle_outline,
                                    ),
                                  )
                                : row['due'] == true
                                ? const Icon(Icons.chevron_right)
                                : null,
                            onTap:
                                !busy &&
                                    (row['due'] == true ||
                                        row['active'] == true) &&
                                    !rows.any(
                                      (r) => r['active'] == true && r != row,
                                    ) &&
                                    academyDestinations.containsKey(
                                      row['gameId'],
                                    )
                                ? () => _open(row)
                                : null,
                          ),
                        ),
                      const SizedBox(height: 12),
                      const Text(
                        'Ta réponse programme la prochaine révision. Une immersion commence par la validation de son plan de plongée.',
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
  String _date(String value) {
    final date = DateTime.parse(value).toLocal();
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
