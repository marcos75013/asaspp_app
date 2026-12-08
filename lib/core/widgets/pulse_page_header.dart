import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pulse_association_header.dart';

class PulsePageHeader extends StatelessWidget implements PreferredSizeWidget {
  const PulsePageHeader({
    super.key,
    required this.title,
    this.associationName,
    this.logoUrl,
    this.backLabel = 'Retour',
    this.backEnabled = true,
    this.showBack = true,
    this.centered = true,
    this.onSwitch,
    this.leading,
    this.actions,
  });

  final String title;
  final String? associationName;
  final String? logoUrl;
  final String backLabel;
  final bool backEnabled;
  final bool showBack;
  final bool centered;
  final VoidCallback? onSwitch;
  final Widget? leading;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = associationName?.trim() ?? '';
    final leadingAction =
        leading ??
        (showBack && Navigator.of(context).canPop()
            ? PulseHeaderAction(
                tooltip: backLabel,
                onPressed: backEnabled
                    ? () => Navigator.of(context).maybePop()
                    : null,
                icon: const BackButtonIcon(),
              )
            : null);
    return AppBar(
      toolbarHeight: preferredSize.height,
      automaticallyImplyLeading: false,
      centerTitle: centered,
      backgroundColor: theme.scaffoldBackgroundColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      systemOverlayStyle:
          (theme.brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: theme.scaffoldBackgroundColor),
      surfaceTintColor: Colors.transparent,
      leadingWidth: 64,
      titleSpacing: leadingAction == null ? 16 : 8,
      leading: leadingAction == null
          ? null
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: 16),
              child: Center(child: leadingAction),
            ),
      actions: actions,
      title: name.isEmpty
          ? Text(title)
          : PulseAssociationHeader(
              name: name,
              logoUrl: logoUrl,
              centered: centered,
              onSwitch: onSwitch,
            ),
    );
  }
}

class PulseHeaderAction extends StatelessWidget {
  const PulseHeaderAction({
    super.key,
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        side: BorderSide(color: colors.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        minimumSize: const Size.square(44),
      ),
      icon: icon,
    );
  }
}
