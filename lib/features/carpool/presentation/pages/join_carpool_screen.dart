import '../../../../core/theme/pulse_theme.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../widgets/carpool_pulse.dart';
import 'create_carpool_screen.dart';

import '../../data/models/carpool_model.dart';
import '../../data/services/carpool_api_service.dart';
import '../../widgets/carpool_card.dart';
import '../../../home/data/models/next_event_model.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';

class JoinCarpoolScreen extends StatefulWidget {
  final NextEventModel event;
  final CarpoolApiService? api;
  final MobileAssociationModel? association;
  const JoinCarpoolScreen({
    super.key,
    required this.event,
    this.api,
    this.association,
  });

  @override
  State<JoinCarpoolScreen> createState() => _JoinCarpoolScreenState();
}

class _JoinCarpoolScreenState extends State<JoinCarpoolScreen> {
  late final CarpoolApiService _api =
      widget.api ?? CarpoolApiService(ApiClient(AuthStorage()));
  List<CarpoolModel> _carpools = const [];
  bool _loading = true;
  String? _error;
  int? _busyPostId, _deleting, _failedDelete;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _revision++;
      _loading = true;
      _error = null;
      _carpools = const [];
    });
    try {
      final posts = await _api.list(widget.event.id);
      if (mounted) {
        setState(
          () => _carpools = posts
              .where((post) => post.active && post.type == 'OFFER')
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Impossible de charger les covoiturages.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleBooking(CarpoolModel carpool) async {
    if (_busyPostId != null) return;
    setState(() {
      _busyPostId = carpool.id;
      _error = null;
    });
    try {
      if (carpool.bookedByCurrentUser) {
        await _api.cancelBooking(carpool.id);
      } else {
        await _api.book(carpool.id);
      }
      if (mounted) await _load();
    } on DioException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.response?.data is Map
              ? (error.response?.data['message'] as String? ??
                    'Impossible de modifier la réservation.')
              : 'Impossible de modifier la réservation.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Impossible de modifier la réservation.');
      }
    } finally {
      if (mounted) setState(() => _busyPostId = null);
    }
  }

  Future<void> _deleteRide(
    BuildContext themedContext,
    CarpoolModel post,
  ) async {
    if (_busyPostId != null || !post.ownedByCurrentUser) return;
    final hasReservations =
        (post.passengers?.isNotEmpty ?? false) ||
        post.remainingSeats < post.totalSeats;
    final departure = post.departureLocation.trim();
    final trip = departure.isEmpty
        ? 'Ton trajet'
        : 'Le trajet au départ de $departure';
    final confirmed = await showDialog<bool>(
      context: themedContext,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce trajet ?'),
        content: Text(
          hasReservations
              ? '$trip sera retiré. Les réservations seront annulées et les passagers seront prévenus.'
              : '$trip sera retiré de cet événement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Garder le trajet'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busyPostId != null) return;
    setState(() {
      _busyPostId = post.id;
      _deleting = post.id;
      _failedDelete = null;
    });
    try {
      await _api.deleteRide(post.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ton trajet a été supprimé.')),
      );
      await _load();
    } catch (_) {
      if (mounted) setState(() => _failedDelete = post.id);
    } finally {
      if (mounted) {
        setState(() {
          _busyPostId = null;
          _deleting = null;
        });
      }
    }
  }

  Future<void> _refresh() async {
    if (!_loading && _busyPostId == null) await _load();
  }

  Future<void> _propose() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateCarpoolScreen(
          event: widget.event,
          api: _api,
          association: widget.association,
        ),
      ),
    );
    if (created == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    final alreadyDriving = _carpools.any((post) => post.ownedByCurrentUser);
    final count = _carpools.length;
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Voir les trajets',
          associationName: widget.association?.associationName,
          logoUrl: widget.association?.logoUrl,
        ),
        body: SafeArea(
          child: Builder(
            builder: (context) => RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: PulseTheme.pagePadding,
                children: [
                  const CarpoolIntro(
                    prefix: 'On y va',
                    accent: 'ensemble ?',
                    description: 'Trouve une place ou propose ton trajet.',
                  ),
                  const SizedBox(height: 16),
                  CarpoolEventCard(
                    title: widget.event.title,
                    subtitle: 'Covoiturages de cet événement',
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Trajets proposés',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!_loading && (count > 0 || _error == null))
                        Text(
                          count == 1 ? '1 trajet' : '$count trajets',
                          style: TextStyle(color: colors.primary),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_error != null && !_loading) ...[
                    Text(_error!, style: TextStyle(color: colors.error)),
                    const SizedBox(height: 8),
                  ],
                  if (alreadyDriving) ...[
                    Text(
                      'Tu proposes déjà un trajet pour cet événement : tu ne peux pas réserver une place dans un autre covoiturage.',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_error != null && _carpools.isEmpty)
                    TextButton(onPressed: _load, child: const Text('Réessayer'))
                  else if (_carpools.isEmpty)
                    const Text('Aucun covoiturage disponible')
                  else
                    for (final carpool in _carpools)
                      CarpoolCard(
                        key: ValueKey((carpool.id, _revision)),
                        post: carpool,
                        loadPassengers: _api.passengers,
                        onDelete:
                            carpool.ownedByCurrentUser && _busyPostId == null
                            ? () => _deleteRide(context, carpool)
                            : null,
                        deleteError: _failedDelete == carpool.id
                            ? 'Suppression impossible. Réessaie.'
                            : null,
                        deleting: _deleting == carpool.id,
                        enabled:
                            (!alreadyDriving || carpool.bookedByCurrentUser) &&
                            _busyPostId == null &&
                            !_loading,
                        onReserve: () => _toggleBooking(carpool),
                      ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colors.surface,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: !_loading && _busyPostId == null
                        ? _propose
                        : null,
                    icon: const Icon(Icons.add),
                    label: const Text('Proposer mon trajet'),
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
