import 'dart:async';
import 'dart:collection';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'chord_synthesizer.dart';
import 'cowdrums_engine.dart';
import 'guitar_sample_bank.dart';

/// Cross-platform audio playback wrapper for synthesized piano and sampled
/// electric guitar chords with an in-memory LRU WAV cache.
/// Lazily creates its [AudioPlayer] and safely ignores platform-channel errors
/// in headless test environments.
class ChordAudioPlayer {
  AudioPlayer? _player;
  AudioPlayer? _drumPlayer;
  bool _disposed = false;

  static const int _maxCacheEntries = 24;
  final LinkedHashMap<String, Uint8List> _wavCache =
      LinkedHashMap<String, Uint8List>();

  static bool get _isTestEnvironment =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> playChord({
    required List<int> midiNotes,
    required SynthInstrument instrument,
    bool arpeggio = false,
    ArpeggioPattern arpeggioPattern = ArpeggioPattern.up,
    int bpm = 90,
    int beats = 4,
    CowdrumsGroove? drumGroove,
    CowdrumsKit drumKit = CowdrumsKit.room,
    double drumVolume = 0.72,
    bool lowMemoryMode = false,
  }) async {
    if (_disposed || midiNotes.isEmpty || _isTestEnvironment) {
      return;
    }

    if (instrument == SynthInstrument.guitar &&
        !GuitarSampleBank.instance.isLoaded) {
      await GuitarSampleBank.instance.ensureLoaded();
      if (_disposed) {
        return;
      }
    }

    final List<int> sorted = List<int>.from(midiNotes)..sort();
    final bool useCache = !(arpeggio && arpeggioPattern == ArpeggioPattern.random);
    final int maxEntries = lowMemoryMode ? 6 : _maxCacheEntries;
    final String drumKey = drumGroove != null
        ? ':drm_${drumGroove.id}_${drumKit.name}_${(drumVolume * 20).round()}_${bpm}_$beats'
        : '';
    final String cacheKey =
        '${instrument.name}:${lowMemoryMode ? "lm_" : ""}${arpeggio ? "arp_${arpeggioPattern.name}_${bpm}_$beats" : "chd"}$drumKey:${sorted.join(",")}';

    Uint8List? wavBytes = useCache ? _wavCache.remove(cacheKey) : null;
    if (wavBytes == null) {
      wavBytes = ChordSynthesizer.synthesizeChordWav(
        midiNotes: sorted,
        instrument: instrument,
        arpeggio: arpeggio,
        arpeggioPattern: arpeggioPattern,
        bpm: bpm,
        beats: beats,
        drumGroove: drumGroove,
        drumKit: drumKit,
        drumVolume: drumVolume,
        lowMemoryMode: lowMemoryMode,
      );
      if (useCache) {
        while (_wavCache.length >= maxEntries) {
          _wavCache.remove(_wavCache.keys.first);
        }
        _wavCache[cacheKey] = wavBytes;
      }
    } else {
      _wavCache[cacheKey] = wavBytes;
    }

    await runZonedGuarded<Future<void>>(
      () async {
        try {
          final AudioPlayer player = _player ??= AudioPlayer();
          await player.stop();
          await player.play(BytesSource(wavBytes!, mimeType: 'audio/wav'));
        } catch (_) {
          // Ignore platform audio errors if no audio device is available.
        }
      },
      (Object error, StackTrace stack) {
        // Swallow unawaited plugin channel errors from AudioPlayer._create().
      },
    );
  }

  Future<void> startDrumLoop({
    required CowdrumsGroove groove,
    required CowdrumsKit kit,
    required int bpm,
    required double volume,
    bool lowMemoryMode = false,
  }) async {
    if (_disposed || _isTestEnvironment) {
      return;
    }
    final int safeBpm = bpm.clamp(40, 240);
    final int maxEntries = lowMemoryMode ? 6 : _maxCacheEntries;
    final String cacheKey = 'drum_loop:${groove.id}:${kit.name}:$safeBpm';

    Uint8List? wavBytes = _wavCache.remove(cacheKey);
    if (wavBytes == null) {
      final double barSec = (60.0 / safeBpm) * 4.0;
      final int totalSamples = (CowdrumsEngine.sampleRate * barSec).round();
      final Float64List pcm = CowdrumsEngine.renderGrooveBar(
        groove: groove,
        kit: kit,
        bpm: safeBpm,
        beats: 4,
        totalSamples: totalSamples,
      );
      wavBytes = ChordSynthesizer.encodeWavPcm16(
        pcm,
        CowdrumsEngine.sampleRate,
      );
      while (_wavCache.length >= maxEntries) {
        _wavCache.remove(_wavCache.keys.first);
      }
      _wavCache[cacheKey] = wavBytes;
    } else {
      _wavCache[cacheKey] = wavBytes;
    }

    await runZonedGuarded<Future<void>>(
      () async {
        try {
          final AudioPlayer drumPlayer = _drumPlayer ??= AudioPlayer();
          await drumPlayer.stop();
          await drumPlayer.setReleaseMode(ReleaseMode.loop);
          await drumPlayer.setVolume(volume.clamp(0.0, 1.0));
          await drumPlayer.play(
            BytesSource(wavBytes!, mimeType: 'audio/wav'),
          );
        } catch (_) {}
      },
      (Object error, StackTrace stack) {},
    );
  }

  Future<void> stopDrumLoop() async {
    if (_disposed || _drumPlayer == null || _isTestEnvironment) {
      return;
    }
    try {
      await _drumPlayer!.stop();
    } catch (_) {}
  }

  Future<void> stop() async {
    if (_disposed || _isTestEnvironment) {
      return;
    }
    try {
      await _player?.stop();
    } catch (_) {}
    try {
      await _drumPlayer?.stop();
    } catch (_) {}
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _wavCache.clear();
    try {
      _player?.dispose();
    } catch (_) {}
    try {
      _drumPlayer?.dispose();
    } catch (_) {}
    _player = null;
    _drumPlayer = null;
  }
}
