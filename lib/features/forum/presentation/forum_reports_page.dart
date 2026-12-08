import 'package:flutter/material.dart';
import '../../../core/widgets/pulse_page_header.dart';
import '../../../core/theme/pulse_theme.dart';
import '../../context/data/models/mobile_association_model.dart';
import '../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../data/forum_repository.dart';
import 'forum_page.dart';

class ForumReportsPage extends StatefulWidget {
  const ForumReportsPage({
    super.key,
    required this.association,
    required this.repository,
    this.alerts,
  });
  final MobileAssociationModel association;
  final ForumRepository repository;
  final ClubAlertsCubit? alerts;
  @override
  State<ForumReportsPage> createState() => _ForumReportsPageState();
}

class _ForumReportsPageState extends State<ForumReportsPage> {
  int page = 0;
  bool saving = false;
  late Future<List<ForumReport>> reports = widget.repository.reports(page);
  void showPage(int next) => setState(() {
    page = next;
    reports = widget.repository.reports(page);
  });

  Future<void> dismiss(ForumReport report) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await widget.repository.dismissReport(report.id);
      if (mounted) showPage(0);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible de traiter le signalement.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Signalements',
          associationName: widget.association.associationName,
          logoUrl: widget.association.logoUrl,
        ),
        body: SafeArea(
          child: ListView(
            padding: PulseTheme.pagePadding,
            children: [
              Text('Signalements', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 12),
              FutureBuilder<List<ForumReport>>(
                future: reports,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return TextButton(
                      onPressed: () => showPage(page),
                      child: const Text('Recharger les signalements'),
                    );
                  }
                  final items = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (items.isEmpty)
                        const Text('Aucun signalement à traiter.'),
                      for (final report in items)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  report.replyId == null
                                      ? 'Sujet signalé'
                                      : 'Réponse signalée',
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(report.reason),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: () async {
                                        await Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => ForumTopicPage(
                                              topicId: report.topicId,
                                              association: widget.association,
                                              alerts: widget.alerts,
                                              repository: widget.repository,
                                            ),
                                          ),
                                        );
                                        if (mounted) showPage(page);
                                      },
                                      child: const Text('Voir la discussion'),
                                    ),
                                    TextButton(
                                      onPressed: saving
                                          ? null
                                          : () => dismiss(report),
                                      child: const Text('Marquer comme traité'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (page > 0)
                        TextButton(
                          onPressed: () => showPage(page - 1),
                          child: const Text('Page précédente'),
                        ),
                      if (items.length == 30)
                        TextButton(
                          onPressed: () => showPage(page + 1),
                          child: const Text('Page suivante'),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
