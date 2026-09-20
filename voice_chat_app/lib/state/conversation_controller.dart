import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../services/audio_capture.dart';
import '../services/audio_playback.dart';
import '../services/voice_transport.dart';
import '../services/websocket_transport.dart';
import 'chat_message.dart';
import 'settings_controller.dart';

enum SessionState { idle, connecting, live, reconnecting, error }

/// ---------------------------------------------------------------------------
/// The conversation loop
/// ---------------------------------------------------------------------------
/// 1. the microphone produces PCM16 frames,
/// 2. each frame is pushed straight down the open connection,
/// 3. the server replies with transcripts and synthesised speech,
/// 4. the speech is queued and played as it arrives.
///
/// Steps 1-4 all run at once, which is what makes it feel like a conversation
/// rather than a walkie-talkie.
class ConversationController extends ChangeNotifier {
  ConversationController({required this.settings});

  final SettingsController settings;

  final AudioCapture _capture = AudioCapture();
  final AudioPlayback _playback =
      AudioPlayback(jitterBufferMs: AppConfig.playbackJitterBufferMs);

  VoiceTransport? _transport;
  StreamSubscription<Uint8List>? _micSubscription;
  StreamSubscription<TransportEvent>? _eventSubscription;
  Timer? _reconnectTimer;

  final List<ChatMessage> _messages = <ChatMessage>[];
  SessionState _state = SessionState.idle;
  String? _statusMessage;
  String? _errorMessage;
  double _micLevel = 0;
  bool _assistantSpeaking = false;
  int _messageCounter = 0;

  // --- Read-only view for the UI -------------------------------------------

  List<ChatMessage> get messages => List<ChatMessage>.unmodifiable(_messages);

  List<ChatMessage> get likedMessages =>
      _messages.where((ChatMessage m) => m.liked).toList().reversed.toList();

  SessionState get state => _state;
  String? get statusMessage => _statusMessage;
  String? get errorMessage => _errorMessage;

  /// 0.0 - 1.0, drives the pulsing ring around the mic button.
  double get micLevel => _micLevel;
  bool get assistantSpeaking => _assistantSpeaking;
  bool get isLive => _state == SessionState.live;
  bool get isBusy =>
      _state == SessionState.connecting || _state == SessionState.reconnecting;

  // --- Public actions -------------------------------------------------------

  Future<void> toggle() => isLive || isBusy ? stop() : start();

  /// Opens the connection and starts streaming the microphone.
  Future<void> start() async {
    if (isLive || isBusy) return;

    _reconnectTimer?.cancel();
    _errorMessage = null;
    _setState(SessionState.connecting);

    try {
      final transport = _createTransport();
      _transport = transport;
      _eventSubscription = transport.events.listen(_onTransportEvent);
      await transport.connect();

      await _playback.start(sampleRate: settings.playbackSampleRate);

      final micStream =
          await _capture.start(sampleRate: settings.micSampleRate);
      _micSubscription = micStream.listen(
        _onMicFrame,
        onError: (Object error) => _fail('Microphone error: $error'),
      );

      _setState(SessionState.live);
    } on MicrophonePermissionException {
      await _teardown();
      _fail('Microphone permission is required to start a conversation.');
    } catch (error) {
      await _teardown();
      _fail('Could not connect to ${settings.serverUrl}\n$error');
    }
  }

  /// Stops streaming and closes the connection.
  Future<void> stop() async {
    _reconnectTimer?.cancel();
    await _teardown();
    _statusMessage = null;
    _assistantSpeaking = false;
    _micLevel = 0;
    _setState(SessionState.idle);
  }

  void toggleLike(String messageId) {
    final index = _messages.indexWhere((ChatMessage m) => m.id == messageId);
    if (index == -1) return;
    _messages[index] = _messages[index].copyWith(liked: !_messages[index].liked);
    notifyListeners();
  }

  void clearTranscript() {
    _messages.clear();
    notifyListeners();
  }

  /// Case-insensitive search over the transcript, newest first.
  List<ChatMessage> search(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return _messages.reversed.toList();
    return _messages
        .where((ChatMessage m) => m.text.toLowerCase().contains(needle))
        .toList()
        .reversed
        .toList();
  }

  // --- Plumbing -------------------------------------------------------------

  /// Swap this out to use WebRTC or any other transport - the rest of the app
  /// does not care which one it is talking to.
  VoiceTransport _createTransport() {
    return WebSocketTransport(
      url: settings.serverUrl,
      micSampleRate: settings.micSampleRate,
      fallbackPlaybackSampleRate: settings.playbackSampleRate,
    );
  }

  void _onMicFrame(Uint8List frame) {
    _transport?.sendAudio(frame);

    final level = AudioCapture.levelOf(frame);
    // Smooth the meter so it glides instead of flickering.
    _micLevel = (_micLevel * 0.6) + (level * 0.4);

    // Barge-in: if the user talks while the assistant is speaking, drop the
    // queued reply immediately and tell the server to stop generating.
    if (_assistantSpeaking && level > 0.35) {
      _playback.flush();
      _assistantSpeaking = false;
      _transport?.sendControl(<String, dynamic>{'type': 'interrupt'});
    }

    notifyListeners();
  }

  void _onTransportEvent(TransportEvent event) {
    switch (event) {
      case TransportReady():
        _statusMessage = null;
        break;

      case TransportAudioStart(sampleRate: final rate):
        _assistantSpeaking = true;
        _statusMessage = null;
        unawaited(_playback.start(sampleRate: rate));
        break;

      case TransportAudio(pcm16: final bytes, sampleRate: final rate):
        _assistantSpeaking = true;
        unawaited(_playback.start(sampleRate: rate));
        _playback.enqueue(bytes);
        break;

      case TransportAudioEnd():
        _playback.markEndOfStream();
        _assistantSpeaking = false;
        break;

      case TransportTranscript(
          text: final text,
          fromUser: final fromUser,
          isFinal: final isFinal,
        ):
        _upsertTranscript(text: text, fromUser: fromUser, isFinal: isFinal);
        break;

      case TransportInterrupt():
        _playback.flush();
        _assistantSpeaking = false;
        break;

      case TransportStatus(message: final message):
        _statusMessage = message.isEmpty ? null : message;
        break;

      case TransportError(message: final message):
        _fail(message);
        return;

      case TransportClosed(reason: final reason):
        if (_state == SessionState.live && settings.autoReconnect) {
          _scheduleReconnect(reason);
        } else if (_state == SessionState.live) {
          unawaited(stop());
        }
        return;
    }
    notifyListeners();
  }

  /// Partial transcripts replace the previous partial from the same speaker;
  /// final ones are appended.
  void _upsertTranscript({
    required String text,
    required bool fromUser,
    required bool isFinal,
  }) {
    if (text.isEmpty) return;

    final lastIndex = _messages.lastIndexWhere(
      (ChatMessage m) => m.fromUser == fromUser,
    );
    final canUpdate = lastIndex != -1 && !_messages[lastIndex].isFinal;

    if (canUpdate) {
      _messages[lastIndex] =
          _messages[lastIndex].copyWith(text: text, isFinal: isFinal);
    } else {
      _messages.add(ChatMessage(
        id: 'm${_messageCounter++}',
        text: text,
        fromUser: fromUser,
        isFinal: isFinal,
      ));
    }
  }

  void _scheduleReconnect(String reason) {
    debugPrint('Connection lost ($reason) - reconnecting');
    _statusMessage = 'Reconnecting...';
    _setState(SessionState.reconnecting);
    unawaited(_teardown());
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(AppConfig.reconnectDelay, () {
      if (_state == SessionState.reconnecting) {
        _setState(SessionState.idle);
        unawaited(start());
      }
    });
  }

  Future<void> _teardown() async {
    await _micSubscription?.cancel();
    _micSubscription = null;
    await _capture.stop();

    await _eventSubscription?.cancel();
    _eventSubscription = null;

    final transport = _transport;
    _transport = null;
    await transport?.close();

    await _playback.stop();
  }

  void _fail(String message) {
    _errorMessage = message;
    _statusMessage = null;
    _micLevel = 0;
    _assistantSpeaking = false;
    unawaited(_teardown());
    _setState(SessionState.error);
  }

  void _setState(SessionState next) {
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    unawaited(_teardown());
    unawaited(_capture.dispose());
    super.dispose();
  }
}
