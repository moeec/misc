import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../state/chat_message.dart';
import '../state/conversation_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/message_bubble.dart';
import '../widgets/mic_button.dart';

/// The conversation screen: tap the mic once and talk normally. Audio streams
/// to the server continuously and the reply is played as it arrives.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final conversation = context.watch<ConversationController>();
    final settings = context.watch<SettingsController>();

    return Column(
      children: <Widget>[
        const _StatusBanner(),
        if (settings.showTranscript)
          Expanded(child: _Transcript(conversation: conversation))
        else
          const Spacer(),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: MicButton(
            state: conversation.state,
            level: conversation.micLevel,
            onPressed: conversation.toggle,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Text(
            _hintFor(conversation),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      ],
    );
  }

  String _hintFor(ConversationController conversation) {
    switch (conversation.state) {
      case SessionState.idle:
        return 'Tap to start talking';
      case SessionState.connecting:
        return 'Connecting to the server...';
      case SessionState.reconnecting:
        return 'Connection dropped - reconnecting...';
      case SessionState.error:
        return 'Tap to try again';
      case SessionState.live:
        return conversation.assistantSpeaking
            ? 'Speaking - just talk to interrupt'
            : 'Listening...';
    }
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner();

  @override
  Widget build(BuildContext context) {
    final conversation = context.watch<ConversationController>();
    final scheme = Theme.of(context).colorScheme;

    final String? error = conversation.errorMessage;
    if (error != null) {
      return _Banner(
        color: scheme.errorContainer,
        textColor: scheme.onErrorContainer,
        icon: Icons.error_outline_rounded,
        text: error,
        // If the microphone was blocked, send the user straight to the OS
        // settings page for this app.
        action: error.toLowerCase().contains('permission')
            ? _BannerAction(
                label: 'Open settings',
                onPressed: openAppSettings,
              )
            : null,
      );
    }

    final String? status = conversation.statusMessage;
    if (status != null) {
      return _Banner(
        color: scheme.secondaryContainer,
        textColor: scheme.onSecondaryContainer,
        icon: Icons.graphic_eq_rounded,
        text: status,
      );
    }

    return const SizedBox(height: 8);
  }
}

class _BannerAction {
  const _BannerAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.textColor,
    required this.icon,
    required this.text,
    this.action,
  });

  final Color color;
  final Color textColor;
  final IconData icon;
  final String text;
  final _BannerAction? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: textColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: textColor, fontSize: 13)),
          ),
          if (action != null)
            TextButton(
              onPressed: action!.onPressed,
              style: TextButton.styleFrom(foregroundColor: textColor),
              child: Text(action!.label),
            ),
        ],
      ),
    );
  }
}

class _Transcript extends StatelessWidget {
  const _Transcript({required this.conversation});

  final ConversationController conversation;

  @override
  Widget build(BuildContext context) {
    final List<ChatMessage> messages = conversation.messages;

    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.surface(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.record_voice_over_outlined,
                  size: 34,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Say something',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Your words and the reply appear here as they are streamed.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: messages.length,
      itemBuilder: (BuildContext context, int index) {
        final ChatMessage message = messages[messages.length - 1 - index];
        return MessageBubble(
          message: message,
          onToggleLike: () => conversation.toggleLike(message.id),
        );
      },
    );
  }
}
