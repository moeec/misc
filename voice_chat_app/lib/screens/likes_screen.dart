import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/chat_message.dart';
import '../state/conversation_controller.dart';
import '../widgets/message_bubble.dart';

/// Lines you tapped the heart on, newest first.
class LikesScreen extends StatelessWidget {
  const LikesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final conversation = context.watch<ConversationController>();
    final List<ChatMessage> liked = conversation.likedMessages;

    if (liked.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.favorite_border_rounded,
                size: 42,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 14),
              Text('No likes yet', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Tap the heart next to any line in the conversation to keep it here.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: liked.length,
      itemBuilder: (BuildContext context, int index) {
        final ChatMessage message = liked[index];
        return MessageBubble(
          message: message,
          onToggleLike: () => conversation.toggleLike(message.id),
        );
      },
    );
  }
}
