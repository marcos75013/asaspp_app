import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/pulse_page_header.dart';

class AcademyActivityHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const AcademyActivityHeader({
    super.key,
    required this.title,
    this.backgroundColor,
    this.actions = const [],
  });

  final String title;
  final Color? backgroundColor;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final background = backgroundColor ?? theme.scaffoldBackgroundColor;
    final accent = Color(dark ? 0xff70ecda : 0xff00695f);
    final canPop = Navigator.of(context).canPop();
    return AppBar(
      toolbarHeight: preferredSize.height,
      automaticallyImplyLeading: false,
      leadingWidth: 64,
      leading: canPop
          ? Padding(
              padding: const EdgeInsetsDirectional.only(start: 16),
              child: Center(
                child: PulseHeaderAction(
                  tooltip: 'Retour',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const BackButtonIcon(),
                ),
              ),
            )
          : null,
      centerTitle: false,
      titleSpacing: canPop ? 12 : 16,
      backgroundColor: background,
      foregroundColor: theme.colorScheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      systemOverlayStyle:
          (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: background),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DIVE ACADEMY',
            style: theme.textTheme.labelSmall?.copyWith(
              color: accent,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      actions: actions,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: accent.withValues(alpha: .23)),
      ),
    );
  }
}
