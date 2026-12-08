import '../../../../core/theme/pulse_theme.dart';
import 'package:flutter/material.dart';

import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../data/models/association_about.dart';
import '../../data/services/association_about_repository.dart';
import '../../../user/data/profile_updates.dart';

class AboutUsPage extends StatefulWidget {
  final AssociationAboutRepository? repository;
  final MobileAssociationModel? association;
  const AboutUsPage({super.key, this.repository, this.association});

  @override
  State<AboutUsPage> createState() => _AboutUsPageState();
}

class _AboutUsPageState extends State<AboutUsPage> {
  late final AssociationAboutRepository _repository =
      widget.repository ?? AssociationAboutApiService(ApiClient(AuthStorage()));
  AssociationAbout? _about;
  _DirectoryTab _tab = _DirectoryTab.bureau;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    profileUpdates.addListener(_load);
  }

  @override
  void dispose() {
    profileUpdates.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _about = null;
    });
    try {
      final about = await _repository.load();
      if (mounted) setState(() => _about = about);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Impossible de charger la présentation.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static IconData? _icon(String value) => switch (value) {
    'HEART' => Icons.favorite,
    'GROUP' => Icons.groups,
    'SHIELD' => Icons.shield,
    'STAR' => Icons.star,
    'LEAF' => Icons.eco,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    final about = _about;
    final presentation = about?.presentation;
    final title = presentation?.title.trim() ?? '';
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'À propos',
          associationName:
              widget.association?.associationName ?? about?.associationName,
          logoUrl: widget.association?.logoUrl ?? about?.logoUrl,
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (title.isEmpty || title == 'Qui sommes-nous')
                  const PulseGradientHeading(
                    prefix: 'Qui',
                    accent: 'sommes-nous',
                  )
                else
                  PulseGradientHeading(accent: title),
                const SizedBox(height: 16),
                if (_loading) const Center(child: CircularProgressIndicator()),
                if (_error != null)
                  _AboutCard(
                    child: Column(
                      children: [
                        Text(
                          _error!,
                          style: TextStyle(color: colors.onSurface),
                        ),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                if (!_loading && _error == null && about != null) ...[
                  if (presentation!.configured &&
                      presentation.introduction.isNotEmpty) ...[
                    _AboutCard(
                      child: Text(
                        presentation.introduction,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (!presentation.configured) ...[
                    _AboutCard(
                      child: Text(
                        'La présentation de cette association n’est pas encore disponible.',
                        style: TextStyle(color: colors.onSurface),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (presentation.configured &&
                      presentation.values.isNotEmpty) ...[
                    _AboutCard(
                      child: Column(
                        children: [
                          for (final value in presentation.values)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_icon(value.icon) case final icon?) ...[
                                    Icon(icon, color: colors.onSurface),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          value.title,
                                          style: TextStyle(
                                            color: colors.onSurface,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          value.text,
                                          style: TextStyle(
                                            color: colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (presentation.configured &&
                      presentation.activities.isNotEmpty) ...[
                    _AboutCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ce que nous faisons',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final activity in presentation.activities)
                            Text(
                              '• $activity',
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                height: 1.6,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text('Organigramme', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  DefaultTabController(
                    length: _DirectoryTab.values.length,
                    initialIndex: _tab.index,
                    child: TabBar(
                      labelPadding: EdgeInsets.zero,
                      onTap: (index) =>
                          setState(() => _tab = _DirectoryTab.values[index]),
                      tabs: [
                        for (final tab in _DirectoryTab.values)
                          Tab(text: tab.label),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._people(about),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Iterable<Widget> _people(AssociationAbout about) sync* {
    final roles = <int, Set<String>>{};
    if (_tab != _DirectoryTab.members) {
      final sectionId = _tab == _DirectoryTab.bureau ? 'BUREAU' : 'ENCADREMENT';
      for (final section in about.displaySections.where(
        (s) => s.id == sectionId,
      )) {
        for (final position in section.orderedPositions) {
          final id = position.membershipId;
          if (id != null && about.members.containsKey(id)) {
            roles.putIfAbsent(id, () => <String>{}).add(position.title);
          }
        }
      }
    }
    final ids = _tab == _DirectoryTab.members ? about.members.keys : roles.keys;
    if (ids.isEmpty) {
      yield Text(_tab.emptyMessage);
    }
    for (final id in ids) {
      final member = about.members[id]!;
      final level = member.level;
      final position = member.position;
      yield Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: MemberAvatar(name: member.name, url: member.avatarUrl),
            title: Text(member.name),
            subtitle: Text(
              [
                if (_tab == _DirectoryTab.bureau)
                  ...roles[id]!.where((role) => role.isNotEmpty),
                if (position != null && position.isNotEmpty)
                  'Poste · $position'
                else if (level == null || level.isEmpty)
                  'Niveau non renseigné'
                else
                  'Niveau · $level',
              ].join('\n'),
            ),
          ),
        ),
      );
    }
  }
}

enum _DirectoryTab {
  bureau('Bureau', 'Aucun membre du bureau renseigné.'),
  coaches('Moniteurs', 'Aucun moniteur renseigné.'),
  members('Membres', 'Aucun membre renseigné.');

  final String label;
  final String emptyMessage;
  const _DirectoryTab(this.label, this.emptyMessage);
}

class _AboutCard extends StatelessWidget {
  final Widget child;
  const _AboutCard({required this.child});

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(padding: PulseTheme.pagePadding, child: child),
  );
}
