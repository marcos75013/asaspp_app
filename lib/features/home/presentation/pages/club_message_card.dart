import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/widgets/pulse_gradient_heading.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../context/data/models/mobile_association_model.dart';
import '../../../messages/data/models/mobile_message_model.dart';
import '../../../messages/presentation/cubit/message_cubit.dart';
import '../../../messages/presentation/cubit/message_state.dart';

class ClubNewsPage extends StatelessWidget {
  const ClubNewsPage({super.key, required this.association});
  final MobileAssociationModel? association;

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Actualités',
          associationName: association?.associationName,
          logoUrl: association?.logoUrl,
        ),
        body: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 1.05,
                colors: [
                  Color.alphaBlend(
                    PulseTheme.purple.withValues(alpha: .08),
                    theme.scaffoldBackgroundColor,
                  ),
                  theme.scaffoldBackgroundColor,
                ],
              ),
            ),
            child: RefreshIndicator(
              onRefresh: context.read<MessageCubit>().loadMessages,
              child: BlocBuilder<MessageCubit, MessageState>(
                builder: (context, state) => CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: PulseTheme.pagePadding,
                      sliver: SliverToBoxAdapter(
                        child: _NewsWidth(
                          child: const PulseGradientHeading(
                            prefix: 'Les',
                            accent: 'actualités du club',
                          ),
                        ),
                      ),
                    ),
                    if (state.status == MessageStatus.loaded &&
                        state.messages.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        sliver: SliverList.builder(
                          itemCount: state.messages.length,
                          itemBuilder: (context, index) => _NewsWidth(
                            child: _MessageCard(message: state.messages[index]),
                          ),
                        ),
                      )
                    else
                      SliverToBoxAdapter(
                        child: _NewsWidth(child: _FeedStatus(state.status)),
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

class _NewsWidth extends StatelessWidget {
  const _NewsWidth({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class ClubMessageCard extends StatelessWidget {
  const ClubMessageCard({super.key, this.association});
  final MobileAssociationModel? association;
  @override
  Widget build(BuildContext context) => BlocBuilder<MessageCubit, MessageState>(
    builder: (context, state) {
      if (state.status != MessageStatus.loaded || state.messages.isEmpty) {
        return _FeedStatus(state.status);
      }
      return Column(
        children: [
          for (final message in state.messages.take(2))
            _MessageCard(
              message: message,
              onTap: () => ClubMessagePage.open(
                context,
                message,
                association: association,
              ),
            ),
        ],
      );
    },
  );
}

class _FeedStatus extends StatelessWidget {
  const _FeedStatus(this.status);
  final MessageStatus status;
  @override
  Widget build(BuildContext context) {
    switch (status) {
      case MessageStatus.initial:
      case MessageStatus.loading:
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(
              semanticsLabel: 'Chargement des messages',
            ),
          ),
        );
      case MessageStatus.error:
        return Center(
          child: TextButton.icon(
            onPressed: context.read<MessageCubit>().loadMessages,
            icon: const Icon(Icons.refresh),
            label: const Text('Messages indisponibles. Réessayer'),
          ),
        );
      case MessageStatus.loaded:
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Aucun message du club pour le moment.'),
        );
    }
  }
}

class ClubMessagePage extends StatelessWidget {
  const ClubMessagePage({super.key, required this.message, this.association});
  final MobileMessageModel message;
  final MobileAssociationModel? association;
  static void open(
    BuildContext context,
    MobileMessageModel message, {
    MobileAssociationModel? association,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ClubMessagePage(message: message, association: association),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Message du club',
          associationName: association?.associationName,
          logoUrl: association?.logoUrl,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: PulseTheme.pagePadding,
            child: _NewsWidth(child: _MessageCard(message: message)),
          ),
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.onTap});
  final MobileMessageModel message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final date = message.publicationDate?.toLocal();
    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MemberAvatar(
                radius: 22,
                name: message.displayName,
                url: message.displayAvatarUrl,
                fallbackGradient: PulseTheme.gradient,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.displayName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      date == null
                          ? 'Message du club'
                          : 'Publié le ${DateFormat("dd/MM/yyyy 'à' HH:mm").format(date)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            message.title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message.content,
            maxLines: onTap == null ? null : 3,
            overflow: onTap == null ? null : TextOverflow.ellipsis,
            style: theme.textTheme.bodyLarge?.copyWith(
              height: 1.45,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
