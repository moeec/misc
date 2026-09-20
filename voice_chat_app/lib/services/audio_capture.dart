import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

/// Thrown when the user has not granted microphone access.
class MicrophonePermissionException implements Exception {
  const MicrophonePermissionException();

  @override
  String toString() => 'Microphone permission denied';
}

/// Captures the microphone as a stream of raw PCM16 frames.
///
/// `record` hands us little-endian, mono, signed 16-bit samples - exactly the
/// format most speech-to-text services want, so no conversion is needed.
class AudioCapture {
  final AudioRecorder _recorder = AudioRecorder();

  bool get isRecording => _isRecording;
  bool _isRecording = false;

  Future<bool> hasPermission() => _recorder.hasPermission();

  /// Starts capturing and returns the frame stream.
  ///
  /// Echo cancellation matters here: without it the microphone picks up the
  /// assistant's own voice coming out of the speaker and the conversation
  /// feeds back on itself.
  Future<Stream<Uint8List>> start({required int sampleRate}) async {
    if (!await _recorder.hasPermission()) {
      throw const MicrophonePermissionException();
    }

    final stream = await _recorder.startStream(
      RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
        echoCancel: true,
        noiseSuppress: true,
        autoGain: true,
      ),
    );
    _isRecording = true;
    return stream;
  }

  Future<void> stop() async {
    if (!_isRecording) return;
    _isRecording = false;
    try {
      await _recorder.stop();
    } catch (_) {
      // Already stopped.
    }
  }

  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
  }

  /// Rough loudness of a frame, 0.0 (silence) to 1.0 (clipping).
  /// Used to drive the level meter around the mic button.
  static double levelOf(Uint8List pcm16) {
    if (pcm16.lengthInBytes < 2) return 0;
    // ByteData copes with buffers that do not start on a 2-byte boundary,
    // which asInt16List would reject.
    final view = ByteData.sublistView(pcm16);
    final sampleCount = pcm16.lengthInBytes ~/ 2;
    var sumSquares = 0.0;
    for (var i = 0; i < sampleCount; i++) {
      final normalised = view.getInt16(i * 2, Endian.little) / 32768.0;
      sumSquares += normalised * normalised;
    }
    final rms = math.sqrt(sumSquares / sampleCount);
    // Spread the useful range out a bit so quiet speech still moves the meter.
    return (rms * 3.2).clamp(0.0, 1.0);
  }
}
