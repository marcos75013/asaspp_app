import '../../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../../notifications/presentation/pages/club_alerts_pages.dart';
import '../../../../core/theme/pulse_theme.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../user/data/profile_updates.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../data/services/ads_repository.dart';
import '../../data/services/mobile_ads_api_service.dart';
import '../data/models/ad_model.dart';
import '../widgets/ad_image.dart';
import '../widgets/ad_photo_carousel.dart';
import 'create_ad_page.dart';

class AdDetailPage extends StatefulWidget {
  final AdModel ad;

  final AdsRepository? repository;

  final bool initiallyManage;
  final MobileAssociationModel? association;
  final ClubAlertsCubit? alerts;

  const AdDetailPage({
    super.key,
    required this.ad,
    this.repository,
    this.initiallyManage = false,
    this.association,
    this.alerts,
  });

  @override
  State<AdDetailPage> createState() => _AdDetailPageState();
}

class _AdDetailPageState extends State<AdDetailPage> {
  late final _repository =
      widget.repository ?? MobileAdsApiService(ApiClient(AuthStorage()));
  final _managementKey = GlobalKey();
  AdModel? _freshAd;
  bool _managingAd = false;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    profileUpdates.addListener(_reloadAd);
    _reloadAd();
    if (widget.initiallyManage && widget.ad.isOwner) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _managementKey.currentContext;
        if (target != null) Scrollable.ensureVisible(target, alignment: .15);
      });
    }
  }

  Future<void> _reloadAd() async {
    if (_managingAd) return;
    final version = ++_requestVersion;
    try {
      final ad = await _repository.getAd(widget.ad.id);
      if (mounted && version == _requestVersion) {
        setState(() => _freshAd = ad);
      }
    } catch (_) {
      // Keep the listing data available when the detail request fails.
    }
  }

  Future<void> _setStatus(AdModel ad, AdStatus status) async {
    if (!ad.isOwner || !ad.isActive || _managingAd) return;
    _requestVersion++;
    setState(() => _managingAd = true);
    try {
      final updated = await _repository.setStatus(ad.id, status);
      if (!mounted) return;
      setState(() => _freshAd = updated);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de modifier le statut.')),
      );
    } finally {
      if (mounted) setState(() => _managingAd = false);
    }
  }

  Future<void> _editAd(AdModel ad) async {
    if (!ad.isOwner || _managingAd) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CreateAdPage(
          repository: _repository,
          ad: ad,
          association: widget.association,
        ),
      ),
    );
    if (mounted) await _reloadAd();
  }

  Future<void> _deleteAd(BuildContext themedContext, AdModel ad) async {
    if (!ad.isOwner || _managingAd) return;
    final confirmed = await showDialog<bool>(
      context: themedContext,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;
        return AlertDialog(
          title: Text(
            ad.type == AdType.vente
                ? 'Supprimer l’annonce vendue ?'
                : 'Supprimer l’annonce ?',
          ),
          content: const Text(
            'L’annonce et ses photos seront supprimées définitivement.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );
    if (!mounted || confirmed != true) return;

    _requestVersion++;
    setState(() => _managingAd = true);
    try {
      await _repository.deleteAd(ad.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _managingAd = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de supprimer l’annonce.')),
      );
    }
  }

  Future<void> _contactSeller(AdModel ad) async {
    final phone = ad.contactPhone?.trim();
    final email = ad.sellerEmail?.trim();
    if ((phone == null || phone.isEmpty) && (email == null || email.isEmpty)) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (phone != null && phone.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.phone),
                title: Text(phone),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _openContact(Uri(scheme: 'tel', path: phone));
                },
              ),
            if (email != null && email.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.email),
                title: Text(email),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _openContact(Uri(scheme: 'mailto', path: email));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openContact(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir le contact.')),
      );
    }
  }

  @override
  void dispose() {
    profileUpdates.removeListener(_reloadAd);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _freshAd ?? widget.ad;

    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    return Theme(
      data: theme,
      child: PopScope(
        canPop: !_managingAd,
        child: Scaffold(
          appBar: PulsePageHeader(
            title: 'Annonce',
            associationName: widget.association?.associationName,
            logoUrl: widget.association?.logoUrl,
            backLabel: 'Retour aux annonces',
            backEnabled: !_managingAd,
            actions: [ClubAlertsAction(alerts: widget.alerts)],
          ),
          body: Builder(
            builder: (context) {
              final accent = marketplaceAccent(context);
              final canContact =
                  ad.contactPhone?.trim().isNotEmpty == true ||
                  ad.sellerEmail?.trim().isNotEmpty == true;
              return SingleChildScrollView(
                padding: PulseTheme.pagePadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AdPhotoCarousel(
                      key: ValueKey(ad.images.join('\n')),
                      adId: ad.id,
                      images: ad.images,
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Text(
                            ad.typeLabel,
                            style: TextStyle(color: accent),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ad.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      ad.priceLabel,
                      style: TextStyle(
                        color: accent,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (ad.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text(
                        'Description',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ad.description,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (ad.isOwner) ...[
                      Text(
                        'Gérer mon annonce',
                        key: _managementKey,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(ad.visibilityLabel),
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _managingAd ? null : () => _editAd(ad),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Modifier mon annonce'),
                      ),
                      const SizedBox(height: 8),
                      if (ad.isActive) ...[
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: theme.brightness == Brightness.dark
                                ? Colors.black
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _managingAd
                              ? null
                              : () => _setStatus(
                                  ad,
                                  ad.status == AdStatus.active
                                      ? AdStatus.closed
                                      : AdStatus.active,
                                ),
                          icon: Icon(
                            ad.status == AdStatus.active
                                ? Icons.pause_circle_outline
                                : Icons.play_circle_outline,
                          ),
                          label: Text(
                            ad.status == AdStatus.active
                                ? 'Mettre en pause'
                                : 'Remettre en ligne',
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.errorContainer,
                          foregroundColor: colors.onErrorContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _managingAd
                            ? null
                            : () => _deleteAd(context, ad),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(
                          ad.type != AdType.vente
                              ? 'Supprimer l’annonce'
                              : ad.status == AdStatus.sold
                              ? 'Supprimer l’annonce vendue'
                              : 'Marquer comme vendue',
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    const Text(
                      'Le vendeur',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: MemberAvatar(
                          radius: 20,
                          url: ad.sellerAvatar,
                          name: ad.sellerName,
                        ),
                        title: Text(
                          ad.sellerName.isEmpty ? 'Membre' : ad.sellerName,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: theme.brightness == Brightness.dark
                            ? Colors.black
                            : Colors.white,
                      ),
                      onPressed: canContact ? () => _contactSeller(ad) : null,
                      child: const Text('Contacter le vendeur'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
