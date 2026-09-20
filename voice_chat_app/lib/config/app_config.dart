/// ---------------------------------------------------------------------------
/// EDIT ME FIRST
/// ---------------------------------------------------------------------------
/// Almost everything you will want to tweak lives in this one file.
/// Anything here can also be changed at runtime from the in-app Settings page.
library;

import 'package:flutter/material.dart';

class AppConfig {
  const AppConfig._();

  /// Name shown in the app bar and on the Profile tab.
  static const String appName = 'Voice Chat';

  /// Default WebSocket endpoint of your voice server.
  ///
  /// Handy hosts while developing:
  ///   Android emulator -> ws://10.0.2.2:8080/ws   (host machine)
  ///   iOS simulator    -> ws://127.0.0.1:8080/ws
  ///   Real device      -> ws://<your-computer-lan-ip>:8080/ws
  ///   Production       -> wss://voice.example.com/ws
  static const String defaultServerUrl = 'ws://10.0.2.2:8080/ws';

  /// Microphone capture format. PCM16 mono is what almost every speech-to-text
  /// service expects. 16 kHz is the usual sweet spot for latency vs quality.
  static const int defaultMicSampleRate = 16000;

  /// Sample rate of the audio the server sends back. Many TTS engines emit
  /// 24 kHz. The server can override this per-response in its `audio_start`
  /// message, so this is only the fallback.
  static const int defaultPlaybackSampleRate = 24000;

  /// How much audio we buffer before playback starts, in milliseconds.
  /// Lower = snappier, higher = more robust on flaky networks.
  static const int playbackJitterBufferMs = 120;

  /// Start streaming as soon as the Home tab opens.
  static const bool defaultAutoConnect = false;

  /// Show the live transcript list on the Home tab.
  static const bool defaultShowTranscript = true;

  /// Reconnect automatically if the socket drops mid-conversation.
  static const bool defaultAutoReconnect = true;

  /// Delay before an automatic reconnect attempt.
  static const Duration reconnectDelay = Duration(seconds: 2);

  /// Accent colour used for the selected navigation item, the mic button and
  /// other highlights. Change this one value to re-skin the whole app.
  static const Color seedColor = Color(0xFF3B6FE0);
}
