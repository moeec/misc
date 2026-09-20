import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';

/// Plays a continuous stream of PCM16 audio through the speaker/earpiece.
///
/// `flutter_pcm_sound` keeps a native ring buffer and calls us back whenever it
/// is running low, so we just keep a queue of samples and hand them over on
/// demand. Feeding silence when the queue is empty keeps the audio unit alive
/// between server responses, which avoids a click at the start of each reply.
class AudioPlayback {
  AudioPlayback({this.jitterBufferMs = 120});

  /// How much audio to accumulate before the first sample is played.
  final int jitterBufferMs;

  final Queue<int> _queue = Queue<int>();
  int _sampleRate = 0;
  bool _started = false;
  bool _priming = true;

  bool get isPlaying => _queue.isNotEmpty;

  /// Number of milliseconds of audio still waiting to be played.
  int get bufferedMs =>
      _sampleRate == 0 ? 0 : (_queue.length * 1000) ~/ _sampleRate;

  /// Prepares the audio output. Safe to call repeatedly; it only reconfigures
  /// the native side when the sample rate actually changes.
  Future<void> start({required int sampleRate}) async {
    if (_started && sampleRate == _sampleRate) {
      _priming = true;
      return;
    }
    await stop();

    _sampleRate = sampleRate;
    _priming = true;
    await FlutterPcmSound.setup(sampleRate: sampleRate, channelCount: 1);
    // Ask for more data once fewer than ~100 ms remain.
    FlutterPcmSound.setFeedThreshold(sampleRate ~/ 10);
    FlutterPcmSound.setFeedCallback(_onFeed);
    await FlutterPcmSound.start();
    _started = true;
  }

  /// Queues one chunk of little-endian PCM16 audio.
  void enqueue(Uint8List pcm16) {
    if (pcm16.lengthInBytes < 2) return;
    // ByteData copes with buffers that do not start on a 2-byte boundary,
    // which asInt16List would reject.
    final view = ByteData.sublistView(pcm16);
    final sampleCount = pcm16.lengthInBytes ~/ 2;
    for (var i = 0; i < sampleCount; i++) {
      _queue.add(view.getInt16(i * 2, Endian.little));
    }

    if (_priming && bufferedMs >= jitterBufferMs) {
      _priming = false;
    }
  }

  /// Tells the player that the server has finished sending this response, so
  /// whatever is left in the queue should be played even if it is shorter than
  /// the jitter buffer.
  void markEndOfStream() {
    if (_queue.isNotEmpty) _priming = false;
  }

  /// Drops everything still queued - used for barge-in, when the user starts
  /// talking over the assistant.
  void flush() {
    _queue.clear();
    _priming = true;
  }

  Future<void> stop() async {
    _queue.clear();
    _priming = true;
    if (!_started) return;
    _started = false;
    _sampleRate = 0;
    try {
      await FlutterPcmSound.release();
    } catch (_) {
      // Nothing to release.
    }
  }

  // -------------------------------------------------------------------------

  void _onFeed(int remainingFrames) {
    // Hand over ~200 ms at a time.
    final chunkSize = _sampleRate == 0 ? 2400 : _sampleRate ~/ 5;
    final frames = List<int>.filled(chunkSize, 0);

    if (!_priming) {
      final take = _queue.length < chunkSize ? _queue.length : chunkSize;
      for (var i = 0; i < take; i++) {
        frames[i] = _queue.removeFirst();
      }
      if (_queue.isEmpty) {
        // Ran dry - wait for the jitter buffer to refill before playing again.
        _priming = true;
      }
    }

    FlutterPcmSound.feed(PcmArrayInt16.fromList(frames));
  }
}
