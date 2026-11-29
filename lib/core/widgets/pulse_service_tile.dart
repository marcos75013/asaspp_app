import '../../features/paiement/presentation/pages/payment_list_page.dart';
import '../../features/quiz/presentation/pages/quiz_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

enum PulseService {
  quiz(
    'Quiz',
    'Teste tes connaissances',
    Icons.quiz_outlined,
    '/quiz',
    'QUIZ',
    Color(0xFF6934B6),
    Color(0xFFD8B8FF),
  ),
  library(
    'Bibliothèque',
    'Documents, liens et ressources',
    Icons.folder_outlined,
    '/documents',
    'DOCUMENT_LIBRARY',
    Color(0xFF00786B),
    Color(0xFF63DBC7),
  ),
  payments(
    'Paiements',
    'Liens de paiement de l’association',
    Icons.payment_outlined,
    '/payments',
    null,
    Color(0xFF0053D6),
    Color(0xFFA9C5FF),
  );

  const PulseService(
    this.label,
    this.description,
    this.icon,
    this.route,
    this.module,
    this.lightAccent,
    this.darkAccent,
  );

  final String label, description, route;
  final IconData icon;
  final String? module;
  final Color lightAccent, darkAccent;

  bool isAvailable(List<String> modules) =>
      module == null || modules.contains(module);
}

class PulseServiceTile extends StatelessWidget {
  final PulseService service;
  final bool compact;

  const PulseServiceTile({
    super.key,
    required this.service,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.brightness == Brightness.dark
        ? service.darkAccent
        : service.lightAccent;
    void open() {
      if (service == PulseService.quiz) {
        QuizPage.open(context);
      } else if (service == PulseService.payments) {
        PaymentListPage.open(context);
      } else {
        context.push(service.route);
      }
    }

    if (compact) {
      return PulseShortcutTile(
        label: service.label,
        icon: service.icon,
        accent: accent,
        onTap: open,
      );
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Color.alphaBlend(
        accent.withValues(alpha: .12),
        theme.colorScheme.surface,
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: open,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        leading: _ShortcutIcon(icon: service.icon, accent: accent),
        title: Text(
          service.label,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(service.description),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class PulseShortcutTile extends StatelessWidget {
  const PulseShortcutTile({
    super.key,
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ShortcutIcon(icon: icon, accent: accent),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ShortcutIcon extends StatelessWidget {
  const _ShortcutIcon({required this.icon, required this.accent});

  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: accent, size: 22),
    );
  }
}
