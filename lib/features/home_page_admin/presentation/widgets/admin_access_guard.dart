import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../context/data/models/association_role.dart';
import '../../../context/data/models/mobile_association_model.dart';

/// Resolves the administrator's membership in the club selected on this device.
class AdminAccessGuard extends StatefulWidget {
  const AdminAccessGuard({
    super.key,
    this.associationId,
    required this.builder,
    this.loadAssociation,
  });

  final int? associationId;
  final Widget Function(BuildContext, MobileAssociationModel) builder;
  final Future<MobileAssociationModel?> Function()? loadAssociation;

  /// Pin a nested editor to the club whose data was used to open it.
  static Future<void> openPage(BuildContext context, Widget child) {
    final source = context.findAncestorStateOfType<_AdminAccessGuardState>();
    final club = source?._association;
    if (club == null || source!._loading) return Future<void>.value();
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AdminAccessGuard(
          associationId: club.associationId,
          loadAssociation: source.widget.loadAssociation,
          builder: (_, _) => child,
        ),
      ),
    );
  }

  @override
  State<AdminAccessGuard> createState() => _AdminAccessGuardState();
}

class _AdminAccessGuardState extends State<AdminAccessGuard>
    with WidgetsBindingObserver {
  MobileAssociationModel? _association;
  bool _loading = true;
  bool _error = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AuthStorage.associationChanges.addListener(_clubChanged);
    _check();
  }

  @override
  void didUpdateWidget(AdminAccessGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.associationId != widget.associationId) _clubChanged();
  }

  Future<MobileAssociationModel?> _load() async {
    final storage = AuthStorage();
    final before = await storage.getActiveAssociationId();
    if (before == null ||
        (widget.associationId != null && widget.associationId != before)) {
      return null;
    }
    try {
      final response = await ApiClient(storage).dio.get<Map<String, dynamic>>(
        '/api/admin-association/context',
        options: Options(headers: {'X-Association-Id': before.toString()}),
      );
      if (before != await storage.getActiveAssociationId()) return null;
      return adminAssociation(response.data, before);
    } on DioException catch (error) {
      if (error.response?.statusCode == 403) return null;
      rethrow;
    }
  }

  Future<void> _check() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final club = await (widget.loadAssociation ?? _load)();
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _association =
            club?.role == AssociationRole.admin &&
                (widget.associationId == null ||
                    club?.associationId == widget.associationId)
            ? club
            : null;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _association = null;
        _loading = false;
        _error = true;
      });
    }
  }

  void _clubChanged() {
    setState(() => _association = null);
    _check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_clubChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final club = _association;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (club != null)
          Offstage(
            offstage: _loading,
            child: ExcludeFocus(
              excluding: _loading,
              child: KeyedSubtree(
                key: ValueKey(club.associationId),
                child: widget.builder(context, club),
              ),
            ),
          ),
        if (_loading)
          Scaffold(
            body: Center(
              child: Semantics(
                liveRegion: true,
                child: const Text('Vérification des droits administrateur…'),
              ),
            ),
          )
        else if (club == null)
          Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _error
                        ? 'Impossible de vérifier vos droits administrateur.'
                        : 'Cet espace est réservé aux administrateurs de l’association.',
                  ),
                  if (_error)
                    TextButton(
                      onPressed: _check,
                      child: const Text('Réessayer'),
                    ),
                  TextButton(
                    onPressed: () => context.go('/home'),
                    child: const Text('Retour à l’accueil'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

MobileAssociationModel? adminAssociation(
  Map<String, dynamic>? context,
  int activeAssociationId,
) {
  final association = context?['association'];
  final roles = context?['roles'];
  if (association is! Map<String, dynamic> ||
      association['id'] != activeAssociationId ||
      association['active'] != true ||
      roles is! List ||
      !roles.contains('ADMIN')) {
    return null;
  }
  return MobileAssociationModel.fromJson({
    ...association,
    'role': 'ADMIN',
    'modules': context?['modules'],
    'type': association['typeCode'],
  });
}
