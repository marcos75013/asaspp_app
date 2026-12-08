import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../home/data/models/next_event_model.dart';
import '../../data/services/carpool_api_service.dart';
import '../carpool_departure_validation.dart';
import '../widgets/carpool_pulse.dart';

class CreateCarpoolScreen extends StatefulWidget {
  final NextEventModel event;

  final MobileAssociationModel? association;
  final CarpoolApiService? api;

  const CreateCarpoolScreen({
    super.key,
    required this.event,
    this.association,
    this.api,
  });

  @override
  State<CreateCarpoolScreen> createState() => _CreateCarpoolScreenState();
}

class _CreateCarpoolScreenState extends State<CreateCarpoolScreen> {
  final _location = TextEditingController();
  late final _api = widget.api ?? CarpoolApiService(ApiClient(AuthStorage()));
  int _seats = 1;
  final _note = TextEditingController();
  DateTime? _departureTime;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _location.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDeparture() async {
    final now = DateTime.now();
    final eventDate = widget.event.startDate.toLocal();
    if (!eventDate.isAfter(now)) {
      setState(() => _error = 'Cet événement a déjà commencé.');
      return;
    }
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(eventDate.year, eventDate.month, eventDate.day),
      initialDate: _departureTime?.isAfter(now) == true
          ? _departureTime
          : eventDate,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_departureTime ?? eventDate),
    );
    if (time == null || !mounted) return;
    final departure = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final error = validateCarpoolDeparture(
      departure: departure,
      eventStart: eventDate,
      now: DateTime.now(),
    );
    setState(() {
      _departureTime = departure;
      _error = error;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final departureError = validateCarpoolDeparture(
      departure: _departureTime,
      eventStart: widget.event.startDate,
      now: DateTime.now(),
    );
    if (_location.text.trim().isEmpty ||
        _location.text.trim().length > 180 ||
        _note.text.trim().length > 500) {
      setState(
        () => _error =
            'Renseigne un lieu de départ et vérifie la longueur du commentaire.',
      );
      return;
    }
    if (departureError != null) {
      setState(() => _error = departureError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _api.create(
        widget.event.id,
        departureLocation: _location.text,
        departureTime: _departureTime!,
        seatCount: _seats,
        note: _note.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.response?.data is Map
              ? (error.response?.data['message'] as String? ??
                    'Impossible de créer le covoiturage.')
              : 'Impossible de créer le covoiturage.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Impossible de créer le covoiturage.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    final caption = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final accent = carpoolAccent(theme);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    InputDecoration decoration(String hint) => InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: colors.surface,
      counterText: '',
      border: fieldBorder,
      enabledBorder: fieldBorder,
    );
    final departure = _departureTime;
    final departureLabel = departure == null
        ? 'Sélectionner le départ'
        : DateFormat("dd/MM/yyyy 'à' HH'h'mm").format(departure);

    return Theme(
      data: theme,
      child: PopScope(
        canPop: !_saving,
        child: Scaffold(
          appBar: PulsePageHeader(
            title: 'Proposer un trajet',
            associationName: widget.association?.associationName,
            logoUrl: widget.association?.logoUrl,
            backEnabled: !_saving,
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: PulseTheme.pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const CarpoolIntro(
                    prefix: 'Je propose',
                    accent: 'un trajet',
                    description: 'Partage la route avec les membres.',
                  ),
                  const SizedBox(height: 16),
                  CarpoolEventCard(
                    title: widget.event.title,
                    subtitle: 'Événement sélectionné',
                    proposing: true,
                  ),
                  const SizedBox(height: 18),
                  Text('Lieu de départ', style: caption),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _location,
                    enabled: !_saving,
                    maxLength: 180,
                    textInputAction: TextInputAction.next,
                    decoration: decoration('Gare, parking, domicile…'),
                  ),
                  const SizedBox(height: 14),
                  Text('Date et heure de départ', style: caption),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colors.surface,
                      foregroundColor: departure == null
                          ? colors.onSurfaceVariant
                          : colors.onSurface,
                      side: BorderSide(color: colors.outlineVariant),
                      alignment: AlignmentDirectional.centerStart,
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _saving ? null : _pickDeparture,
                    icon: const Icon(Icons.schedule_outlined, size: 20),
                    label: Text(departureLabel),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Départ au plus tard le ${DateFormat("dd/MM/yyyy 'à' HH'h'mm").format(widget.event.startDate.toLocal())}.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Places disponibles',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'Retirer une place',
                            color: accent,
                            onPressed: _saving || _seats == 1
                                ? null
                                : () => setState(() => _seats--),
                            icon: const Icon(Icons.remove),
                          ),
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                _seats == 1 ? '1 place' : '$_seats places',
                                textAlign: TextAlign.center,
                                style: caption,
                              ),
                            ),
                          ),
                          IconButton.filledTonal(
                            tooltip: 'Ajouter une place',
                            color: accent,
                            onPressed: _saving
                                ? null
                                : () => setState(() => _seats++),
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Commentaire', style: caption),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _note,
                    enabled: !_saving,
                    maxLength: 500,
                    maxLines: 2,
                    decoration: decoration(
                      'Matériel, bagages, retour possible…',
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_error case final error?) ...[
                    Text(error, style: TextStyle(color: colors.error)),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    style: carpoolActionStyle(theme),
                    child: Text(
                      _saving ? 'Publication…' : 'Publier mon trajet',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
