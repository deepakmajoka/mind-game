import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'storage_service.dart';

/// Musical scale note indices for MindAge piano games (C4 through C5).
enum PianoNote {
  c4(261.63, 'C4'),
  d4(293.66, 'D4'),
  e4(329.63, 'E4'),
  f4(349.23, 'F4'),
  g4(392.00, 'G4'),
  a4(440.00, 'A4'),
  b4(493.88, 'B4'),
  c5(523.25, 'C5');

  const PianoNote(this.frequencyHz, this.label);

  final double frequencyHz;
  final String label;
}

/// Zero-asset pure-Dart piano synthesizer & pre-cached BytesSource player.
class PianoSoundService {
  PianoSoundService(
    this._storage, {
    int poolSize = 5,
    bool enableAudioPlayback = true,
  })  : _poolSize = poolSize,
        _enableAudioPlayback = enableAudioPlayback {
    _precacheNotes();
  }

  final StorageService _storage;
  final int _poolSize;
  final bool _enableAudioPlayback;

  final Map<PianoNote, Uint8List> _pcmWavBuffers = {};
  final Map<PianoNote, BytesSource> _cachedSources = {};
  final List<AudioPlayer> _playerPool = [];
  int _poolCursor = 0;
  bool _poolInitialized = false;
  bool _disposed = false;

  /// Pre-computes all 8 PCM WAV note buffers and BytesSource wrappers upfront
  /// for instant zero-latency playback during gameplay.
  void _precacheNotes() {
    for (final note in PianoNote.values) {
      final bytes = synthesizePianoWav(note.frequencyHz);
      _pcmWavBuffers[note] = bytes;
      _cachedSources[note] = BytesSource(bytes, mimeType: 'audio/wav');
    }
  }

  void _ensurePoolReady() {
    if (_poolInitialized || !_enableAudioPlayback || _disposed) return;
    _poolInitialized = true;
    try {
      for (int i = 0; i < _poolSize; i++) {
        final player = AudioPlayer();
        unawaited(player.setReleaseMode(ReleaseMode.stop).catchError((_) {}));
        _playerPool.add(player);
      }
    } catch (_) {
      // Gracefully ignore missing audio platform channels in test environments.
    }
  }

  /// Exposes pre-cached WAV byte buffer for a note (useful for tests/inspection).
  Uint8List? bufferFor(PianoNote note) => _pcmWavBuffers[note];

  /// Plays [note] immediately from pre-cached memory buffers, respecting mute state.
  void playNote(PianoNote note, {double volume = 0.85}) {
    if (_disposed || _storage.isMuted || !_enableAudioPlayback) return;
    final source = _cachedSources[note];
    if (source == null) return;

    _ensurePoolReady();
    if (_playerPool.isEmpty) return;

    final player = _playerPool[_poolCursor % _playerPool.length];
    _poolCursor = (_poolCursor + 1) % _playerPool.length;

    unawaited(_playOnPlayer(player, source, volume.clamp(0.0, 1.0)));
  }

  Future<void> _playOnPlayer(
    AudioPlayer player,
    BytesSource source,
    double volume,
  ) async {
    try {
      await player.stop();
      await player.play(source, volume: volume);
    } catch (_) {
      // Ignore transient platform audio channel exceptions.
    }
  }

  /// Releases all pooled audio players.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final players = List<AudioPlayer>.from(_playerPool);
    _playerPool.clear();
    for (final player in players) {
      try {
        await player.dispose();
      } catch (_) {}
    }
  }

  /// Synthesizes an in-memory 16-bit mono PCM WAV buffer with a warm electric
  /// piano harmonic envelope (fundamental + overtones + fast attack + exp decay).
  static Uint8List synthesizePianoWav(
    double frequencyHz, {
    int sampleRate = 22050,
    double durationSeconds = 0.62,
  }) {
    final sampleCount = (sampleRate * durationSeconds).round();
    final dataByteLength = sampleCount * 2;
    final buffer = ByteData(44 + dataByteLength);

    // RIFF header
    buffer.setUint8(0, 0x52); // R
    buffer.setUint8(1, 0x49); // I
    buffer.setUint8(2, 0x46); // F
    buffer.setUint8(3, 0x46); // F
    buffer.setUint32(4, 36 + dataByteLength, Endian.little);
    buffer.setUint8(8, 0x57); // W
    buffer.setUint8(9, 0x41); // A
    buffer.setUint8(10, 0x56); // V
    buffer.setUint8(11, 0x45); // E

    // fmt chunk
    buffer.setUint8(12, 0x66); // f
    buffer.setUint8(13, 0x6D); // m
    buffer.setUint8(14, 0x74); // t
    buffer.setUint8(15, 0x20); // space
    buffer.setUint32(16, 16, Endian.little); // Subchunk1Size for PCM
    buffer.setUint16(20, 1, Endian.little); // PCM format
    buffer.setUint16(22, 1, Endian.little); // Mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
    buffer.setUint16(32, 2, Endian.little); // BlockAlign
    buffer.setUint16(34, 16, Endian.little); // BitsPerSample

    // data chunk
    buffer.setUint8(36, 0x64); // d
    buffer.setUint8(37, 0x61); // a
    buffer.setUint8(38, 0x74); // t
    buffer.setUint8(39, 0x61); // a
    buffer.setUint32(40, dataByteLength, Endian.little);

    const double attackSeconds = 0.008;
    const double releaseSeconds = 0.025;
    const double twoPi = 2.0 * math.pi;

    for (int i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;

      // Fast hammer strike attack + smooth natural decay + zero-click tail
      final attackEnv = t < attackSeconds ? (t / attackSeconds) : 1.0;
      final remaining = durationSeconds - t;
      final releaseEnv =
          remaining < releaseSeconds ? (remaining / releaseSeconds).clamp(0.0, 1.0) : 1.0;

      final mainDecay = math.exp(-4.4 * t);
      final brightDecay = math.exp(-8.5 * t);

      // Warm electric-piano harmonic blend
      final fundamental = math.sin(twoPi * frequencyHz * t) * 1.0;
      final h2 = math.sin(twoPi * frequencyHz * 2.0 * t) * 0.36 * brightDecay;
      final h3 = math.sin(twoPi * frequencyHz * 3.0 * t) * 0.14 * brightDecay;
      final h4 = math.sin(twoPi * frequencyHz * 4.0 * t) * 0.05 * math.exp(-14.0 * t);

      final raw = (fundamental * mainDecay + h2 + h3 + h4) * attackEnv * releaseEnv;
      // Normalize slightly below clipping so chords/overtones never distort.
      final pcm = (raw * 0.62 * 32767.0).round().clamp(-32768, 32767);
      buffer.setInt16(44 + i * 2, pcm, Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}
