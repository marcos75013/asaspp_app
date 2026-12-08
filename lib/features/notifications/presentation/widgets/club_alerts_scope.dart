import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../data/club_alert_api.dart';
import '../../data/talk_push.dart';
import '../cubit/club_alerts_cubit.dart';

class ClubAlertsScope extends StatefulWidget {
  const ClubAlertsScope({
    super.key,
    required this.client,
    required this.memberId,
    required this.association,
    required this.child,
  });

  final ApiClient client;
  final int? memberId;
  final MobileAssociationModel? association;
  final Widget child;

  static ClubAlertsCubit? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ClubAlertsBinding>()?.alerts;

  (int?, int?, bool, bool, bool) get _scope => (
    memberId,
    association?.associationId,
    association?.modules.contains('CARPOOLING') ?? false,
    association?.modules.contains('EVENTS') ?? false,
    association?.modules.contains('CLUB_COMMUNICATION') ?? false,
  );

  @override
  State<ClubAlertsScope> createState() => _ClubAlertsScopeState();
}

class _ClubAlertsScopeState extends State<ClubAlertsScope> {
  ClubAlertsCubit? _alerts;
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _loadClub();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _schedulePolling(state);
        if (state == AppLifecycleState.resumed) _alerts?.refresh();
      },
    );
  }

  void _schedulePolling(AppLifecycleState? state) {
    _timer?.cancel();
    if (_alerts != null && state == AppLifecycleState.resumed) {
      _timer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _alerts?.pollPersonalAlerts(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant ClubAlertsScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._scope != widget._scope) _loadClub();
  }

  void _loadClub() {
    _timer?.cancel();
    _alerts?.close();
    final association = widget.association;
    final memberId = widget.memberId;
    if (association == null || memberId == null || memberId <= 0) {
      _alerts = null;
      return;
    }
    _alerts = ClubAlertsCubit(
      api: ClubAlertApi(
        widget.client,
        associationId: association.associationId,
      ),
      push: TalkPush(
        widget.client,
        member: memberId,
        club: association.associationId,
      ),
      memberId: memberId,
      association: association,
      modules: association.modules,
    )..initialize();
    _schedulePolling(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _alerts?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _ClubAlertsBinding(alerts: _alerts, child: widget.child);
}

class _ClubAlertsBinding extends InheritedWidget {
  const _ClubAlertsBinding({required this.alerts, required super.child});

  final ClubAlertsCubit? alerts;

  @override
  bool updateShouldNotify(_ClubAlertsBinding oldWidget) =>
      alerts != oldWidget.alerts;
}
