import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'voice_transport.dart';

/// A [VoiceTransport] built on a plain WebSocket.
///
/// Wire protocol (all text frames are JSON, all binary frames are raw PCM16):
///
///   client -> server
///     {"type":"start","format":"pcm16","sampleRate":16000,"channels":1}
///     <binary>  microphone audio, ~20-100 ms per frame
///     {"type":"stop"}
///
///   server -> client
///     {"type":"ready"}
///     {"type":"status","message":"thinking"}
///     {"type":"transcript","role":"user","text":"hello","final":false}
///     {"type":"audio_start","sampleRate":24000}
///     <binary>  synthesised speech
///     {"type":"audio_end"}
///     {"type":"interrupt"}
///     {"type":"error","message":"..."}
///
/// See `server/server.py` for a runnable reference implementation.
class WebSocketTransport implements VoiceTransport {
  WebSocketTransport({
    required this.url,
    required this.micSampleRate,
    required this.fallbackPlaybackSampleRate,
  });

  final String url;
  final int micSampleRate;
  final int fallbackPlaybackSampleRate;

  final StreamController<TransportEvent> _events =
      StreamController<TransportEvent>.broadcast();
  WebSocketChannel? _channel;
  late int _incomingSampleRate = fallbackPlaybackSampleRate;
  bool _closed = false;

  @override
  Stream<TransportEvent> get events => _events.stream;

  @override
  Future<void> connect() async {
    final channel = WebSocketChannel.connect(Uri.parse(url));
    await channel.ready; // throws if the handshake fails
    _channel = channel;

    channel.stream.listen(
      _onFrame,
      onError: (Object error) => _emit(TransportError('$error')),
      onDone: () => _emit(TransportClosed(
        channel.closeReason ?? 'Connection closed',
      )),
      cancelOnError: false,
    );

    sendControl(<String, dynamic>{
      'type': 'start',
      'format': 'pcm16',
      'sampleRate': micSampleRate,
      'channels': 1,
    });
    _emit(const TransportReady());
  }

  @override
  void sendAudio(Uint8List pcm16) {
    final channel = _channel;
    if (channel == null || _closed) return;
    channel.sink.add(pcm16);
  }

  @override
  void sendControl(Map<String, dynamic> message) {
    final channel = _channel;
    if (channel == null || _closed) return;
    channel.sink.add(jsonEncode(message));
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      _channel?.sink.add(jsonEncode(<String, dynamic>{'type': 'stop'}));
      await _channel?.sink.close();
    } catch (_) {
      // Socket already gone - nothing to do.
    }
    _channel = null;
    await _events.close();
  }

  // -------------------------------------------------------------------------

  void _onFrame(dynamic frame) {
    if (frame is String) {
      _onControlFrame(frame);
    } else if (frame is Uint8List) {
      _emit(TransportAudio(frame, _incomingSampleRate));
    } else if (frame is List<int>) {
      _emit(TransportAudio(Uint8List.fromList(frame), _incomingSampleRate));
    }
  }

  void _onControlFrame(String raw) {
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      json = decoded;
    } catch (_) {
      _emit(TransportStatus(raw));
      return;
    }

    switch (json['type'] as String? ?? '') {
      case 'ready':
        _emit(const TransportReady());
        break;
      case 'audio_start':
        _incomingSampleRate =
            (json['sampleRate'] as num?)?.toInt() ?? _incomingSampleRate;
        _emit(TransportAudioStart(_incomingSampleRate));
        break;
      case 'audio_end':
        _emit(const TransportAudioEnd());
        break;
      case 'transcript':
        _emit(TransportTranscript(
          text: json['text'] as String? ?? '',
          fromUser: (json['role'] as String? ?? 'user') == 'user',
          isFinal: json['final'] as bool? ?? true,
        ));
        break;
      case 'interrupt':
        _emit(const TransportInterrupt());
        break;
      case 'status':
        _emit(TransportStatus(json['message'] as String? ?? ''));
        break;
      case 'error':
        _emit(TransportError(json['message'] as String? ?? 'Unknown error'));
        break;
      default:
        // Unknown message types are ignored so the server can add new ones
        // without breaking older clients.
        break;
    }
  }

  void _emit(TransportEvent event) {
    if (!_events.isClosed) _events.add(event);
  }
}
