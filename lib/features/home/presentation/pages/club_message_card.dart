import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../../../messages/data/models/mobile_message_model.dart';
import '../../../messages/presentation/cubit/message_cubit.dart';
import '../../../messages/presentation/cubit/message_state.dart';

class ClubMessageCard extends StatelessWidget {
  const ClubMessageCard({super.key, this.showMessageLabel = false});

  final bool showMessageLabel;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MessageCubit, MessageState>(
      builder: (context, state) {
        if (state.status == MessageStatus.loaded && state.messages.isNotEmpty) {
          return Column(
            children: [
              for (final message in state.messages)
                _MessageCard(
                  onTap: () => ClubMessagePage.open(context, message),
                  title: message.title,
                  content: message.content,
                  author: _messageAuthor(message),
                  avatarUrl: message.authorAvatarUrl,
                  showMessageLabel: showMessageLabel,
                ),
            ],
          );
        }
        final message = state.messages.firstOrNull;
        final title = message?.title.trim().isNotEmpty == true
            ? message!.title
            : 'Message du club';
        final content = switch (state.status) {
          MessageStatus.initial ||
          MessageStatus.loading => 'Chargement du message…',
          MessageStatus.error => 'Le message du club est indisponible.',
          MessageStatus.loaded when message == null =>
            'Aucun message du club pour le moment.',
          _ => message!.content,
        };
        final author = message?.authorName.trim().isNotEmpty == true
            ? message!.authorName
            : 'Le club';

        return _MessageCard(
          title: title,
          content: content,
          author: author,
          avatarUrl: message?.authorAvatarUrl,
        );
      },
    );
  }
}

String _messageAuthor(MobileMessageModel message) {
  final signature = message.signature?.trim();
  if (signature != null && signature.isNotEmpty) return signature;
  return message.authorName.trim().isNotEmpty ? message.authorName : 'Le club';
}

class ClubMessagePage extends StatelessWidget {
  const ClubMessagePage({super.key, required this.message});

  final MobileMessageModel message;

  static void open(BuildContext context, MobileMessageModel message) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClubMessagePage(message: message),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: const PulsePageHeader(title: 'Message du club'),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: PulseTheme.pagePadding,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: _MessageCard(
                  title: message.title,
                  content: message.content,
                  author: _messageAuthor(message),
                  avatarUrl: message.authorAvatarUrl,
                  expanded: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  final String title;
  final String content;
  final String author;
  final String? avatarUrl;
  final VoidCallback? onTap;
  final bool showMessageLabel;
  final bool expanded;

  const _MessageCard({
    required this.title,
    required this.content,
    required this.author,
    required this.avatarUrl,
    this.onTap,
    this.showMessageLabel = false,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MemberAvatar(radius: 18, url: avatarUrl, name: author),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(author, style: theme.textTheme.labelLarge),
                        if (showMessageLabel)
                          Text(
                            'Message du club',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: expanded
                    ? theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      )
                    : theme.textTheme.titleMedium?.copyWith(
                        fontWeight: showMessageLabel ? FontWeight.w700 : null,
                      ),
              ),
              SizedBox(height: expanded ? 12 : 4),
              Text(
                content,
                maxLines: expanded ? null : 3,
                overflow: expanded ? null : TextOverflow.ellipsis,
                style: expanded
                    ? theme.textTheme.bodyLarge?.copyWith(height: 1.5)
                    : TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
