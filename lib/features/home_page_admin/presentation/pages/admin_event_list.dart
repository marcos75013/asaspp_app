import '../widgets/admin_access_guard.dart';
import 'package:flutter/material.dart';

import '../../data/admin_api.dart';
import 'admin_page_frame.dart';
import 'admin_event_form.dart';

class AdminEventList extends StatefulWidget {
  final bool training;
  final AdminApi api;

  const AdminEventList({super.key, required this.training, required this.api});

  @override
  State<AdminEventList> createState() => _AdminEventListState();
}

class _AdminEventListState extends State<AdminEventList> {
  late Future<({List<Map<String, dynamic>> items, bool last})> _result;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _result = _load();
  }

  Future<({List<Map<String, dynamic>> items, bool last})> _load() =>
      widget.api.eventPage(training: widget.training, page: _page);

  void _reload(int page) => setState(() {
    _page = page;
    _result = _load();
  });

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    body: FutureBuilder(
      future: _result,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data;
        if (data == null) {
          return Center(
            child: TextButton(
              onPressed: () => _reload(_page),
              child: const Text('Chargement impossible. Réessayer'),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AdminFormTitle(
              'Les',
              widget.training ? 'entraînements' : 'événements',
            ),
            if (data.items.isEmpty)
              const ListTile(title: Text('Aucune date à modifier.')),
            for (final event in data.items)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(
                    widget.training
                        ? Icons.fitness_center
                        : Icons.event_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(event['title'] as String),
                  subtitle: Text(
                    _dateLabel(context, event['startDate'] as String?),
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () async {
                    await AdminAccessGuard.openPage(
                      context,
                      AdminEventForm(
                        training: widget.training,
                        api: widget.api,
                        occurrence: event,
                      ),
                    );
                    if (mounted) _reload(_page);
                  },
                ),
              ),
            if (_page > 0 || !data.last)
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  if (_page > 0)
                    TextButton(
                      onPressed: () => _reload(_page - 1),
                      child: const Text('Page précédente'),
                    ),
                  if (!data.last)
                    TextButton(
                      onPressed: () => _reload(_page + 1),
                      child: const Text('Page suivante'),
                    ),
                ],
              ),
          ],
        );
      },
    ),
  );

  String _dateLabel(BuildContext context, String? raw) {
    final date = DateTime.tryParse(raw ?? '')?.toLocal();
    if (date == null) return '';
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatShortDate(date)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }
}
