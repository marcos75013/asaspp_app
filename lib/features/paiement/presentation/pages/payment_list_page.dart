import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/widgets/pulse_appearance_menu.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../data/payment_links.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/cubit/context_cubit.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../../notifications/presentation/pages/club_alerts_pages.dart';
import '../../../notifications/presentation/widgets/club_alerts_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

typedef PaymentPageContext = ({
  MobileAssociationModel? association,
  ClubAlertsCubit? alerts,
});

class PaymentListPage extends StatefulWidget {
  final PaymentLinksRepository? repository;
  final PaymentPageContext? club;
  const PaymentListPage({super.key, this.repository, this.club});

  static void open(BuildContext context) {
    final PaymentPageContext club = (
      association: context
          .read<ContextCubit?>()
          ?.state
          .context
          ?.currentAssociation,
      alerts: ClubAlertsScope.of(context),
    );
    context.push('/payments', extra: club);
  }

  @override
  State<PaymentListPage> createState() => _PaymentListPageState();
}

class _PaymentListPageState extends State<PaymentListPage> {
  late final PaymentLinksRepository repository =
      widget.repository ?? PaymentLinksApi(ApiClient(AuthStorage()));
  late Future<List<PaymentLink>> payments;
  @override
  void initState() {
    super.initState();
    payments = repository.list();
  }

  void reload() => setState(() => payments = repository.list());
  Future<void> openPayment(PaymentLink item) async {
    try {
      final uri = Uri.parse(item.url);
      if (!['https', 'http'].contains(uri.scheme.toLowerCase()) ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('Lien invalide');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible d’ouvrir ce lien de paiement.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    final accents = PulseTheme.headingGradient(theme.brightness).colors;
    final club = widget.club?.association;
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Paiements',
          associationName: club?.associationName ?? 'MultiAsso',
          logoUrl: club?.logoUrl,
          leading: PulseHeaderAction(
            tooltip: 'Retour',
            icon: const BackButtonIcon(),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/home');
              }
            },
          ),
          actions: [
            const PulseAppearanceMenu(),
            ClubAlertsAction(alerts: widget.club?.alerts),
          ],
        ),
        body: SafeArea(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 1,
                colors: [
                  Color.alphaBlend(
                    accents.last.withValues(alpha: .09),
                    theme.scaffoldBackgroundColor,
                  ),
                  theme.scaffoldBackgroundColor,
                ],
              ),
            ),
            child: FutureBuilder<List<PaymentLink>>(
              future: payments,
              builder: (context, snapshot) {
                final links = snapshot.data ?? const <PaymentLink>[];
                return RefreshIndicator(
                  onRefresh: () async {
                    reload();
                    await payments;
                  },
                  child: ListView(
                    padding: PulseTheme.pagePadding,
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Text(
                        'VIE PRATIQUE',
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w800,
                          color: accents.last,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const PulseGradientHeading(
                        prefix: 'Mes',
                        accent: 'paiements',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tes licences, inscriptions et cotisations.',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Paiements disponibles',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (snapshot.connectionState != ConnectionState.done)
                        const Center(child: CircularProgressIndicator())
                      else if (snapshot.hasError || links.isEmpty) ...[
                        Text(
                          snapshot.hasError
                              ? 'Impossible de charger les paiements.'
                              : 'Aucun lien de paiement disponible.',
                        ),
                        TextButton(
                          onPressed: reload,
                          child: Text(
                            snapshot.hasError ? 'Réessayer' : 'Actualiser',
                          ),
                        ),
                      ] else ...[
                        for (final item in links)
                          _PaymentCard(
                            item: item,
                            onOpen: () => openPayment(item),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.check, size: 18, color: accents.first),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Redirection vers la plateforme externe de l’association.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: accents.first,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  final PaymentLink item;
  final VoidCallback onOpen;
  const _PaymentCard({required this.item, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = item.title.toLowerCase();
    final membership =
        title.contains('cotisation') || title.contains('adhésion');
    final accent = membership
        ? PulseTheme.headingGradient(theme.brightness).colors.first
        : colors.primary;
    final subtitle = item.description.isNotEmpty
        ? item.description
        : Uri.tryParse(item.url)?.host ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            InkWell(
              onTap: onOpen,
              child: Row(
                children: [
                  Container(
                    height: 44,
                    width: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      membership
                          ? Icons.people_outline
                          : title.contains('licence')
                          ? Icons.verified_user_outlined
                          : Icons.credit_card_outlined,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onOpen,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  foregroundColor: colors.onSurface,
                  side: BorderSide(color: colors.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Accéder au paiement ↗',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
