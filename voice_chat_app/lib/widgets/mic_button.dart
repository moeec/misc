import 'package:flutter/material.dart';

import '../state/conversation_controller.dart';

/// The big round talk button, with a ring that grows with the microphone
/// level so you can see that your voice is actually getting through.
class MicButton extends StatelessWidget {
  const MicButton({
    super.key,
    required this.state,
    required this.level,
    required this.onPressed,
  });

  final SessionState state;
  final double level;
  final VoidCallback onPressed;

  bool get _active =>
      state == SessionState.live ||
      state == SessionState.connecting ||
      state == SessionState.reconnecting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ringColor = _active ? scheme.primary : scheme.outlineVariant;

    return Semantics(
      button: true,
      label: _active ? 'Stop conversation' : 'Start conversation',
      child: GestureDetector(
        onTap: onPressed,
        child: SizedBox(
          width: 180,
          height: 180,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              // Outer ring reacts to how loudly you are speaking.
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 120 + (level * 60),
                height: 120 + (level * 60),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ringColor.withValues(alpha: 0.18),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 116,
                height: 116,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _active ? scheme.primary : scheme.surfaceContainerHighest,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: (_active ? scheme.primary : Colors.black)
                          .withValues(alpha: 0.25),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: state == SessionState.connecting ||
                        state == SessionState.reconnecting
                    ? Padding(
                        padding: const EdgeInsets.all(38),
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: scheme.onPrimary,
                        ),
                      )
                    : Icon(
                        _active ? Icons.stop_rounded : Icons.mic_none_rounded,
                        size: 48,
                        color: _active
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
