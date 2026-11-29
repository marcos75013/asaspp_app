part of 'forum_page.dart';

const _icons = {
  'chat': Icons.chat_bubble_outline,
  'question': Icons.help_outline,
  'waves': Icons.waves,
  'plane': Icons.flight,
  'bag': Icons.shopping_bag_outlined,
  'coffee': Icons.coffee_outlined,
};
const _iconLabels = {
  'chat': 'Discussion',
  'question': 'Question',
  'waves': 'Vagues',
  'plane': 'Voyage',
  'bag': 'Matériel',
  'coffee': 'Détente',
};
const _colorLabels = {
  'teal': 'Turquoise',
  'blue': 'Bleu',
  'purple': 'Violet',
  'amber': 'Ambre',
  'pink': 'Rose',
};
Color _accent(BuildContext context, String name) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final colors = PulseTheme.headingGradient(
    Theme.of(context).brightness,
  ).colors;
  return switch (name) {
    'teal' => colors.first,
    'blue' => colors[1],
    'amber' => dark ? const Color(0xffffce66) : const Color(0xff805600),
    'pink' => dark ? const Color(0xffffa6c1) : const Color(0xffa52455),
    _ => colors.last,
  };
}

class _TalkScreen extends StatelessWidget {
  final _Club club;
  final String eyebrow, title, subtitle;
  final String? accent;
  final List<Widget> children;
  final Widget? footer;
  final bool busy;
  const _TalkScreen({
    required this.club,
    required this.title,
    this.accent,
    this.subtitle = '',
    this.eyebrow = 'MULTIASSO TALK',
    required this.children,
    this.busy = false,
    this.footer,
  });
  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    final accentColor = PulseTheme.headingGradient(
      theme.brightness,
    ).colors.last;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: colors.surface,
          border: inputBorder,
          enabledBorder: inputBorder,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
        ),
      ),
      child: PopScope(
        canPop: !busy,
        child: Scaffold(
          appBar: PulsePageHeader(
            title: 'Forum',
            associationName: club.association.associationName,
            logoUrl: club.association.logoUrl,
            backEnabled: !busy,
            actions: [ClubAlertsAction(alerts: club.alerts)],
          ),
          bottomNavigationBar: footer == null
              ? null
              : Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: SafeArea(top: false, child: footer!),
                ),
          body: SafeArea(
            bottom: footer == null,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topRight,
                  radius: 1,
                  colors: [
                    Color.alphaBlend(
                      accentColor.withValues(alpha: .09),
                      theme.scaffoldBackgroundColor,
                    ),
                    theme.scaffoldBackgroundColor,
                  ],
                ),
              ),
              child: ListView(
                padding: PulseTheme.pagePadding,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Text(
                    eyebrow,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accentColor,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (accent != null)
                    PulseGradientHeading(prefix: title, accent: accent!)
                  else
                    Text(
                      title,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String title, subtitle;
  const _Banner({required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: PulseTheme.gradient,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Colors.white)),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  final String text;
  const _Section(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
  );
}

class _Author extends StatelessWidget {
  final ForumPost post;
  const _Author({required this.post});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      MemberAvatar(
        url: post.authorAvatarUrl,
        name: post.author,
        radius: 20,
        fallbackGradient: PulseTheme.gradient,
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              post.author,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              DateFormat('dd/MM/yyyy · HH:mm').format(post.createdAt),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ],
  );
}

class _SpaceTile extends StatelessWidget {
  final ForumSpace space;
  final VoidCallback onTap;
  const _SpaceTile({required this.space, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final color = _accent(context, space.color);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(_icons[space.icon] ?? Icons.forum_outlined, color: color),
        ),
        title: Text(
          space.name,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${space.topicCount} sujet${space.topicCount > 1 ? 's' : ''}',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  const _Action({
    required this.label,
    required this.onPressed,
    this.secondary = false,
  });
  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final child = Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.w700),
    );
    if (secondary) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: shape,
          ),
          onPressed: onPressed,
          child: child,
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: onPressed != null ? PulseTheme.gradient : null,
        color: onPressed == null
            ? Theme.of(context).colorScheme.outlineVariant
            : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          foregroundColor: Colors.white,
          shape: shape,
        ),
        onPressed: onPressed,
        child: child,
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(20),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _Retry extends StatelessWidget {
  final VoidCallback onRetry;
  const _Retry({required this.onRetry});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Text('Chargement impossible.'),
      TextButton(onPressed: onRetry, child: const Text('Réessayer')),
    ],
  );
}

class _PageList<T> extends StatefulWidget {
  final Future<List<T>> Function(int) load;
  final Widget Function(T) tile;
  final DateTime Function(T)? chatDay;
  final String empty;
  const _PageList({
    super.key,
    required this.load,
    required this.tile,
    this.chatDay,
    required this.empty,
  });
  @override
  State<_PageList<T>> createState() => _PageListState<T>();
}

class _PageListState<T> extends State<_PageList<T>> {
  final items = <T>[];
  int page = 0;
  bool loading = true, failed = false, hasMore = true;
  @override
  void initState() {
    super.initState();
    fetch();
  }

  Future<void> fetch() async {
    try {
      final result = await widget.load(page);
      if (!mounted) return;
      setState(() {
        items.addAll(result);
        page++;
        hasMore = result.length >= ForumRepository.pageSize;
        loading = false;
        failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          loading = false;
        });
      }
    }
  }

  void next() {
    if (loading) return;
    setState(() => loading = true);
    fetch();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < items.length; i++) ...[
        if (widget.chatDay case final day?)
          if (i == 0 || !DateUtils.isSameDay(day(items[i - 1]), day(items[i])))
            PulseChatDay(date: day(items[i])),
        widget.tile(items[i]),
      ],
      if (loading)
        const _Loading()
      else if (failed)
        _Retry(onRetry: next)
      else if (items.isEmpty)
        Text(widget.empty)
      else if (hasMore)
        TextButton(onPressed: next, child: const Text('Afficher la suite')),
    ],
  );
}
