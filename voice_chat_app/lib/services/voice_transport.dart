import 'dart:typed_data';

/// ---------------------------------------------------------------------------
/// Transport abstraction
/// ---------------------------------------------------------------------------
/// The app talks to the server through this interface only. The bundled
/// implementation is [WebSocketTransport], but you can drop in WebRTC (or gRPC,
/// or a vendor's realtime SDK) by writing another class that implements
/// [VoiceTransport] and returning it from `ConversationController._createTransport`.
abstract class VoiceTransport {
  /// Everything the server tells us: audio, transcripts, status, errors.
  Stream<TransportEvent> get events;

  /// Open the connection and announce the audio format we are about to send.
  Future<void> connect();

  /// Push one frame of microphone audio (PCM16, little endian, mono).
  void sendAudio(Uint8List pcm16);

  /// Send a JSON control message, e.g. `{'type': 'stop'}`.
  void sendControl(Map<String, dynamic> message);

  /// Close the connection and release resources.
  Future<void> close();
}

/// ---------------------------------------------------------------------------
/// Events coming back from the server
/// ---------------------------------------------------------------------------
sealed class TransportEvent {
  const TransportEvent();
}

/// The connection is up and the server acknowledged our audio format.
class TransportReady extends TransportEvent {
  const TransportReady();
}

/// A chunk of synthesised speech to play. [pcm16] is little-endian mono PCM.
class TransportAudio extends TransportEvent {
  const TransportAudio(this.pcm16, this.sampleRate);

  final Uint8List pcm16;
  final int sampleRate;
}

/// The server is about to start a new spoken response.
class TransportAudioStart extends TransportEvent {
  const TransportAudioStart(this.sampleRate);

  final int sampleRate;
}

/// The server finished speaking.
class TransportAudioEnd extends TransportEvent {
  const TransportAudioEnd();
}

/// A (possibly partial) transcript line.
class TransportTranscript extends TransportEvent {
  const TransportTranscript({
    required this.text,
    required this.fromUser,
    required this.isFinal,
  });

  final String text;
  final bool fromUser;
  final bool isFinal;
}

/// The user started talking over the response: drop whatever is queued.
class TransportInterrupt extends TransportEvent {
  const TransportInterrupt();
}

/// Free-form status text from the server ("thinking", "transcribing", ...).
class TransportStatus extends TransportEvent {
  const TransportStatus(this.message);

  final String message;
}

class TransportError extends TransportEvent {
  const TransportError(this.message);

  final String message;
}

class TransportClosed extends TransportEvent {
  const TransportClosed(this.reason);

  final String reason;
}
