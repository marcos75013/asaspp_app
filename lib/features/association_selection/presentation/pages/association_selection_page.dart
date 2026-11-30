import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_association_header.dart';
import '../../../context/data/models/association_role.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../context/data/models/mobile_context_model.dart';

class AssociationSelectionPage extends StatefulWidget {
  final MobileContextModel mobileContext;

  const AssociationSelectionPage({super.key, required this.mobileContext});

  @override
  State<AssociationSelectionPage> createState() =>
      _AssociationSelectionPageState();
}

class _AssociationSelectionPageState extends State<AssociationSelectionPage> {
  final AuthStorage _authStorage = AuthStorage();

  MobileAssociationModel? _selectedAssociation;
  MobileAssociationModel? _openingAssociation;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    _selectedAssociation = widget.mobileContext.currentAssociation;
  }

  Future<void> _continue() async {
    final association = _selectedAssociation;
    if (association == null || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (await _authStorage.getActiveAssociationId() !=
          association.associationId) {
        await ApiClient(_authStorage).releaseTalkPush();
      }
      await _authStorage.saveActiveAssociationId(association.associationId);
      if (mounted) setState(() => _openingAssociation = association);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de sélectionner cette association. Réessaie.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final associations = widget.mobileContext.associations;
    final theme = PulseTheme.build(Theme.of(context).brightness);
    if (_openingAssociation case final opening?) {
      return Theme(
        data: theme,
        child: _ClubWelcome(
          association: opening,
          onComplete: () {
            if (mounted) context.go('/home');
          },
        ),
      );
    }
    final colors = theme.colorScheme;
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Mes associations')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                shrinkWrap: true,
                padding: PulseTheme.pagePadding,
                children: [
                  Text(
                    'Choisir une association',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sélectionne le club que tu souhaites ouvrir.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  if (associations.isEmpty)
                    const Text('Aucune association disponible.'),
                  for (final association in associations)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        selected:
                            _selectedAssociation?.associationId ==
                            association.associationId,
                        selectedTileColor: colors.primaryContainer,
                        title: PulseAssociationHeader(
                          name: association.associationName,
                          logoUrl: association.logoUrl,
                          caption: association.role == AssociationRole.admin
                              ? 'Administrateur'
                              : 'Membre',
                        ),
                        trailing: Icon(
                          _selectedAssociation?.associationId ==
                                  association.associationId
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                        ),
                        onTap: _loading
                            ? null
                            : () => setState(
                                () => _selectedAssociation = association,
                              ),
                      ),
                    ),
                  if (_error != null)
                    Text(_error!, style: TextStyle(color: colors.error)),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _loading || _selectedAssociation == null
                        ? null
                        : _continue,
                    child: Text(_loading ? 'Ouverture…' : 'Continuer'),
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

class _ClubWelcome extends StatelessWidget {
  const _ClubWelcome({required this.association, required this.onComplete});

  final MobileAssociationModel association;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final logo = association.logoUrl?.trim();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fallback = Icon(
      Icons.groups_outlined,
      size: 68,
      color: theme.colorScheme.primary,
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: reduceMotion
                  ? const Duration(milliseconds: 350)
                  : const Duration(milliseconds: 850),
              curve: Curves.easeOutCubic,
              onEnd: onComplete,
              builder: (context, progress, child) => reduceMotion
                  ? child!
                  : Opacity(
                      opacity: progress,
                      child: Transform.scale(
                        scale: 0.85 + 0.15 * progress,
                        child: child,
                      ),
                    ),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 132,
                      child: logo == null || logo.isEmpty
                          ? fallback
                          : Image.network(
                              const ApiConfig().resolveUrl(logo),
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => fallback,
                            ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      association.associationName,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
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
