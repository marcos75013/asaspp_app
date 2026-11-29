import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../home/data/models/next_event_model.dart';
import '../../../home/data/services/mobile_event_api_service.dart';
import '../../../notifications/presentation/pages/club_alerts_pages.dart';
import '../../../user/presentation/pages/member_profile_page.dart';
import 'training_detail_page.dart';

class TrainingCalendarPage extends StatefulWidget {
  final ApiClient? apiClient;
  const TrainingCalendarPage({super.key, this.apiClient});
  @override
  State<TrainingCalendarPage> createState() => _TrainingCalendarPageState();
}

enum _AgendaFilter {
  upcoming('À venir'),
  mine('Mes événements'),
  past('Passés');

  const _AgendaFilter(this.label);
  final String label;
}

DateTime _dayOffset(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

const _weekdays = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
const _months = [
  'Janvier',
  'Février',
  'Mars',
  'Avril',
  'Mai',
  'Juin',
  'Juillet',
  'Août',
  'Septembre',
  'Octobre',
  'Novembre',
  'Décembre',
];

class _TrainingCalendarPageState extends State<TrainingCalendarPage> {
  late final _client = widget.apiClient ?? ApiClient(AuthStorage());
  List<NextEventModel> _occurrences = [];
  Set<int> _eventIds = {};
  _AgendaFilter _filter = _AgendaFilter.upcoming;
  DateTime _weekAnchor = DateTime.now();
  DateTime? _selectedDay;
  bool _loading = true;
  String? _error;
  int? _saving;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _occurrences = [];
    });
    try {
      final [trainings, events] = await Future.wait([
        _loadOccurrences('trainings'),
        _loadOccurrences('events', includePast: true),
      ]);
      if (mounted) {
        setState(() {
          _occurrences = [...trainings, ...events];
          _eventIds = events.map((event) => event.id).toSet();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Impossible de charger l’agenda.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<NextEventModel>> _loadOccurrences(
    String resource, {
    bool includePast = false,
  }) async {
    final all = <NextEventModel>[];
    for (var page = 0; ; page++) {
      final response = await _client.dio.get<Map<String, dynamic>>(
        '/api/mobile/$resource',
        queryParameters: {
          'page': page,
          'size': 50,
          if (includePast) 'includePast': true,
        },
      );
      final data = response.data!;
      final content = data['content'] as List;
      all.addAll(
        content.map(
          (item) =>
              NextEventModel.fromJson(Map<String, dynamic>.from(item as Map)),
        ),
      );
      if (data['last'] != false || content.isEmpty) return all;
    }
  }

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = DateUtils.isSameDay(_selectedDay, day) ? null : day;
      if (_selectedDay != null && _filter != _AgendaFilter.mine) {
        _filter = day.isBefore(DateUtils.dateOnly(DateTime.now()))
            ? _AgendaFilter.past
            : _AgendaFilter.upcoming;
      }
    });
  }

  void _moveWeek(int weeks) {
    setState(() {
      final day = _dayOffset(_selectedDay ?? _weekAnchor, 7 * weeks);
      _weekAnchor = day;
      _selectedDay = day;
      if (_filter != _AgendaFilter.mine) {
        _filter = day.isBefore(DateUtils.dateOnly(DateTime.now()))
            ? _AgendaFilter.past
            : _AgendaFilter.upcoming;
      }
    });
  }

  Future<void> _respond(
    NextEventModel event,
    ParticipationStatus status,
  ) async {
    setState(() {
      _saving = event.id;
      _error = null;
    });
    try {
      final result = await MobileEventApiService(
        _client,
      ).setParticipation(event.id, status);
      if (mounted) {
        setState(
          () => _occurrences = _occurrences
              .map((e) => e.id == event.id ? result : e)
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Impossible d’enregistrer ta réponse.');
      }
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobileContext = context.watch<ContextCubit?>()?.state.context;
    final association = mobileContext?.currentAssociation;
    final now = DateTime.now();
    final day = _selectedDay;
    final events =
        _occurrences.where((event) {
          final selectedDate =
              day == null ||
              DateUtils.isSameDay(event.startDate.toLocal(), day);
          return selectedDate &&
              switch (_filter) {
                _AgendaFilter.upcoming =>
                  !event.startDate.isBefore(now) || day != null,
                _AgendaFilter.past => event.startDate.isBefore(now),
                _AgendaFilter.mine =>
                  event.participation == ParticipationStatus.going ||
                      event.participation == ParticipationStatus.maybe ||
                      event.participation == ParticipationStatus.waitlisted,
              };
        }).toList()..sort(
          (a, b) => _filter == _AgendaFilter.past
              ? b.startDate.compareTo(a.startDate)
              : a.startDate.compareTo(b.startDate),
        );
    final dates = <DateTime, List<NextEventModel>>{};
    for (final event in events) {
      dates
          .putIfAbsent(DateUtils.dateOnly(event.startDate.toLocal()), () => [])
          .add(event);
    }
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Agenda',
          associationName: association?.associationName,
          logoUrl: association?.logoUrl,
          showBack: false,
          centered: false,
          actions: const [ClubAlertsAction(), ProfileHeaderAction()],
          onSwitch:
              mobileContext != null && mobileContext.associations.length > 1
              ? () => context.go('/association-selection', extra: mobileContext)
              : null,
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: PulseTheme.pagePadding,
            children: [
              const PulseGradientHeading(prefix: 'Ton', accent: 'agenda'),
              const SizedBox(height: 8),
              const Text('Les meilleurs moments se vivent ensemble.'),
              const SizedBox(height: 14),
              _AgendaWeek(
                anchor: _weekAnchor,
                scheduledDays: {
                  for (final event in _occurrences)
                    DateUtils.dateOnly(event.startDate.toLocal()),
                },
                selected: day,
                onSelect: _selectDay,
                onMove: _moveWeek,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (final filter in _AgendaFilter.values)
                    ChoiceChip(
                      label: Text(filter.label),
                      selected: filter == _filter,
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        _filter = filter;
                        _selectedDay = null;
                        _weekAnchor = DateTime.now();
                      }),
                    ),
                ],
              ),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else ...[
                if (_error != null)
                  ListTile(
                    title: Text(_error!),
                    trailing: IconButton(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                if (events.isEmpty && _error == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Text(
                      day == null
                          ? 'Aucun rendez-vous pour ce filtre.'
                          : 'Aucun rendez-vous pour cette journée.',
                    ),
                  ),
                for (final entry in dates.entries)
                  ..._section(entry.value.first.date, entry.value, now: now),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _section(
    String title,
    List<NextEventModel> events, {
    required DateTime now,
  }) => [
    Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 10),
      child: Builder(
        builder: (context) => Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    ),
    for (final event in events)
      _TrainingCard(
        event: event,
        onOpen: () => _open(event),
        canRespond: !event.startDate.isBefore(now),
        isEvent: _eventIds.contains(event.id),
        onRespond: _saving == null ? (status) => _respond(event, status) : null,
      ),
  ];

  void _open(NextEventModel event) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TrainingDetailPage(
          training: event,
          isEvent: _eventIds.contains(event.id),
          apiClient: _client,
          association: context
              .read<ContextCubit?>()
              ?.state
              .context
              ?.currentAssociation,
        ),
      ),
    );
  }
}

class _AgendaWeek extends StatelessWidget {
  const _AgendaWeek({
    required this.anchor,
    required this.scheduledDays,
    required this.selected,
    required this.onSelect,
    required this.onMove,
  });

  final DateTime anchor;
  final Set<DateTime> scheduledDays;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = PulseAccent.blue.colors(theme.brightness);
    final activeDay = selected ?? anchor;
    final monday = _dayOffset(anchor, DateTime.monday - anchor.weekday);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_months[activeDay.month - 1]} ${activeDay.year}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              onPressed: () => onMove(-1),
              tooltip: 'Semaine précédente',
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              onPressed: () => onMove(1),
              tooltip: 'Semaine suivante',
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (var index = 0; index < 7; index++) ...[
              if (index > 0) const SizedBox(width: 4),
              Expanded(
                child: _dayTile(context, _dayOffset(monday, index), palette),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _dayTile(
    BuildContext context,
    DateTime day,
    ({Color foreground, Color background}) palette,
  ) {
    final highlighted = DateUtils.isSameDay(day, selected ?? anchor);
    final color = highlighted ? Colors.white : palette.foreground;
    final hasOccurrence = scheduledDays.contains(day);
    final label = _weekdays[day.weekday - 1];
    final radius = BorderRadius.circular(12);
    return Semantics(
      selected: DateUtils.isSameDay(day, selected),
      label:
          '$label ${day.day} ${_months[day.month - 1]}'
          '${hasOccurrence ? ', rendez-vous prévu' : ''}',
      button: true,
      child: Material(
        borderRadius: radius,
        color: palette.background,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: highlighted
                ? const LinearGradient(
                    colors: [PulseTheme.blue, PulseTheme.purple],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  )
                : null,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: () => onSelect(day),
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${day.day}',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox.square(
                      dimension: 5,
                      child: hasOccurrence
                          ? DecoratedBox(
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  const _TrainingCard({
    required this.event,
    required this.onOpen,
    required this.canRespond,
    required this.isEvent,
    required this.onRespond,
  });

  final NextEventModel event;
  final VoidCallback onOpen;
  final bool canRespond;
  final bool isEvent;
  final ValueChanged<ParticipationStatus>? onRespond;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? const Color(0xFF80E4D4) : const Color(0xFF006A60);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Tooltip(
                    message: '${event.date} ${event.startDate.year}',
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${event.startDate.day}',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: colors.onPrimaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _shortMonth(event.month),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          [
                            if (event.site.trim().isNotEmpty) event.site,
                            event.time,
                          ].join(' · '),
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
                ],
              ),
              TextButton.icon(
                onPressed: onOpen,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  foregroundColor: accent,
                  alignment: Alignment.centerLeft,
                ),
                icon: const Icon(Icons.group_outlined, size: 18),
                label: Text(
                  '${event.goingCount} présent(s) · Voir les participants',
                ),
              ),
              if (event.participation == ParticipationStatus.waitlisted)
                const Text('Inscrit sur liste d’attente'),
              if (event.message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(event.message),
                ),
              if (canRespond)
                Row(
                  children: [
                    for (final (status, label, selectedColor) in [
                      (
                        ParticipationStatus.going,
                        isEvent ? 'Je viens' : 'Présent',
                        PulseTheme.attendancePresent,
                      ),
                      if (isEvent)
                        (
                          ParticipationStatus.maybe,
                          'Peut-être',
                          PulseTheme.attendanceMaybe,
                        ),
                      (
                        ParticipationStatus.notGoing,
                        isEvent ? 'Non' : 'Absent',
                        PulseTheme.attendanceAbsent,
                      ),
                    ]) ...[
                      if (status != ParticipationStatus.going)
                        const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          selected: event.participation == status,
                          child: OutlinedButton(
                            onPressed: onRespond == null
                                ? null
                                : () => onRespond!(status),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: event.participation == status
                                  ? PulseTheme.onAttendanceSelection
                                  : colors.onSurface,
                              backgroundColor: event.participation == status
                                  ? selectedColor
                                  : colors.surface,
                              side: BorderSide(
                                color: event.participation == status
                                    ? selectedColor
                                    : colors.outline,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(label, textAlign: TextAlign.center),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _shortMonth(String month) => switch (month) {
  'mars' => 'MARS',
  'juin' => 'JUIN',
  'juillet' => 'JUIL',
  _ => month.substring(0, 3).toUpperCase(),
};
