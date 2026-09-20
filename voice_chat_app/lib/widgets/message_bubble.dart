import 'package:flutter/material.dart';

import '../state/chat_message.dart';
import '../theme/app_theme.dart';

/// A single transcript line. Tap the heart to save it to the Likes tab.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.onToggleLike,
    this.showLikeButton = true,
  });

  final ChatMessage message;
  final VoidCallback? onToggleLike;
  final bool showLikeButton;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fromUser = message.fromUser;
    final background = fromUser ? scheme.primary : AppTheme.surface(context);
    final foreground = fromUser ? scheme.onPrimary : scheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment:
            fromUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          if (!fromUser && showLikeButton) _LikeButton(message: message, onTap: onToggleLike),
          Flexible(
            child: AnimatedOpacity(
              opacity: message.isFinal ? 1 : 0.65,
              duration: const Duration(milliseconds: 200),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(fromUser ? 20 : 6),
                    bottomRight: Radius.circular(fromUser ? 6 : 20),
                  ),
                ),
                child: Text(
                  message.text,
                  style: TextStyle(color: foreground, fontSize: 15, height: 1.35),
                ),
              ),
            ),
          ),
          if (fromUser && showLikeButton) _LikeButton(message: message, onTap: onToggleLike),
        ],
      ),
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.message, required this.onTap});

  final ChatMessage message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return const SizedBox(width: 8);
    return IconButton(
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        message.liked ? Icons.favorite : Icons.favorite_border,
        size: 18,
        color: message.liked
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.outline,
      ),
      tooltip: message.liked ? 'Remove from Likes' : 'Save to Likes',
    );
  }
}
