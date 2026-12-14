import 'dart:async';
import 'dart:collection';
import 'dart:io' show Directory, File, Platform;
import 'dart:isolate';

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
  StreamSubscription<void>? _completeSub;
  File? _activeProgTempFile;
  Future<void> _playerQueue = Future<void>.value();
  int _playGeneration = 0;
  bool _disposed = false;

  static const int _maxCacheEntries = 24;
  final LinkedHashMap<String, Uint8List> _wavCache =
      LinkedHashMap<String, Uint8List>();

  static bool get _isTestEnvironment =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> _enqueuePlayerOp(Future<void> Function() op) {
    final Future<void> next = _playerQueue.then((_) => op()).catchError((_) {});
    _playerQueue = next;
    return next;
  }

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
    final int gen = ++_playGeneration;

    if (instrument == SynthInstrument.guitar &&
        !GuitarSampleBank.instance.isLoaded) {
      await GuitarSampleBank.instance.ensureLoaded();
      if (_disposed || gen != _playGeneration) {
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

    if (_disposed || gen != _playGeneration) {
      return;
    }

    await runZonedGuarded<Future<void>>(
      () => _enqueuePlayerOp(() async {
        if (_disposed || gen != _playGeneration) return;
        try {
          await _completeSub?.cancel();
          _completeSub = null;
          await _drumPlayer?.stop();
          if (_disposed || gen != _playGeneration) return;
          final AudioPlayer player = _player ??= AudioPlayer();
          await player.stop();
          if (_disposed || gen != _playGeneration) return;
          await player.setReleaseMode(ReleaseMode.stop);
          if (_disposed || gen != _playGeneration) return;
          await player.play(BytesSource(wavBytes!, mimeType: 'audio/wav'));
        } catch (_) {
          // Ignore platform audio errors if no audio device is available.
        }
      }),
      (Object error, StackTrace stack) {
        // Swallow unawaited plugin channel errors from AudioPlayer._create().
      },
    );
  }

  /// Renders and plays an entire chord progression as one continuous,
  /// sample-accurate WAV buffer (including arpeggio and optional CowDrums).
  Future<void> playProgression({
    required List<List<int>> chordMidiNotes,
    required List<int> chordBeats,
    required SynthInstrument instrument,
    bool arpeggio = false,
    ArpeggioPattern arpeggioPattern = ArpeggioPattern.up,
    int bpm = 90,
    CowdrumsGroove? drumGroove,
    CowdrumsKit drumKit = CowdrumsKit.room,
    double drumVolume = 0.72,
    bool lowMemoryMode = false,
    bool loop = false,
    VoidCallback? onStarted,
    VoidCallback? onComplete,
  }) async {
    if (_disposed || chordMidiNotes.isEmpty) {
      return;
    }
    if (_isTestEnvironment) {
      onStarted?.call();
      return;
    }
    final int gen = ++_playGeneration;

    if (instrument == SynthInstrument.guitar &&
        !GuitarSampleBank.instance.isLoaded) {
      await GuitarSampleBank.instance.ensureLoaded();
      if (_disposed || gen != _playGeneration) {
        return;
      }
    }

    final int safeBpm = bpm.clamp(40, 240);
    final bool useCache =
        !(arpeggio && arpeggioPattern == ArpeggioPattern.random);
    final int maxEntries = lowMemoryMode ? 4 : 8;
    final String chordsKey = <String>[
      for (int i = 0; i < chordMidiNotes.length; i++)
        '${(List<int>.from(chordMidiNotes[i])..sort()).join(",")}@${i < chordBeats.length ? chordBeats[i] : 4}',
    ].join('|');
    final String drumKey = drumGroove != null
        ? ':drm_${drumGroove.id}_${drumKit.name}_${(drumVolume * 20).round()}'
        : '';
    final String cacheKey =
        'prog:${instrument.name}:${lowMemoryMode ? "lm_" : ""}${loop ? "lp_" : ""}${arpeggio ? "arp_${arpeggioPattern.name}" : "chd"}:$safeBpm$drumKey:$chordsKey';

    Uint8List? wavBytes = useCache ? _wavCache.remove(cacheKey) : null;
    if (wavBytes == null) {
      final List<List<int>> plainChords = <List<int>>[
        for (final List<int> c in chordMidiNotes) List<int>.from(c),
      ];
      final List<int> plainBeats = List<int>.from(chordBeats);
      final Map<int, Float64List>? plainGuitarBank =
          instrument == SynthInstrument.guitar &&
                  GuitarSampleBank.instance.samples.isNotEmpty
              ? Map<int, Float64List>.from(GuitarSampleBank.instance.samples)
              : null;

      Uint8List rendered;
      if (kIsWeb) {
        rendered = ChordSynthesizer.synthesizeProgressionWav(
          chordMidiNotes: plainChords,
          chordBeats: plainBeats,
          instrument: instrument,
          guitarSamples: plainGuitarBank,
          arpeggio: arpeggio,
          arpeggioPattern: arpeggioPattern,
          bpm: safeBpm,
          drumGroove: drumGroove,
          drumKit: drumKit,
          drumVolume: drumVolume,
          lowMemoryMode: lowMemoryMode,
          loop: loop,
        );
      } else {
        try {
          rendered = await Isolate.run(
            () => ChordSynthesizer.synthesizeProgressionWav(
              chordMidiNotes: plainChords,
              chordBeats: plainBeats,
              instrument: instrument,
              guitarSamples: plainGuitarBank,
              arpeggio: arpeggio,
              arpeggioPattern: arpeggioPattern,
              bpm: safeBpm,
              drumGroove: drumGroove,
              drumKit: drumKit,
              drumVolume: drumVolume,
              lowMemoryMode: lowMemoryMode,
              loop: loop,
            ),
          );
        } catch (_) {
          rendered = ChordSynthesizer.synthesizeProgressionWav(
            chordMidiNotes: plainChords,
            chordBeats: plainBeats,
            instrument: instrument,
            guitarSamples: plainGuitarBank,
            arpeggio: arpeggio,
            arpeggioPattern: arpeggioPattern,
            bpm: safeBpm,
            drumGroove: drumGroove,
            drumKit: drumKit,
            drumVolume: drumVolume,
            lowMemoryMode: lowMemoryMode,
            loop: loop,
          );
        }
      }
      if (_disposed || gen != _playGeneration) {
        return;
      }
      wavBytes = rendered;
      if (useCache) {
        while (_wavCache.length >= maxEntries) {
          _wavCache.remove(_wavCache.keys.first);
        }
        _wavCache[cacheKey] = rendered;
      }
    } else {
      _wavCache[cacheKey] = wavBytes;
    }

    if (_disposed || gen != _playGeneration) {
      return;
    }

    await runZonedGuarded<Future<void>>(
      () => _enqueuePlayerOp(() async {
        if (_disposed || gen != _playGeneration) return;
        try {
          await _completeSub?.cancel();
          _completeSub = null;
          await _drumPlayer?.stop();
          if (_disposed || gen != _playGeneration) return;

          // Recreate AudioPlayer for progression playback so Android MediaPlayer
          // never reuses stale buffer/loop state when switching drum kits.
          final AudioPlayer? prevPlayer = _player;
          _player = null;
          if (prevPlayer != null) {
            try {
              await prevPlayer.stop();
            } catch (_) {}
            try {
              await prevPlayer.dispose();
            } catch (_) {}
          }
          if (_disposed || gen != _playGeneration) return;

          final AudioPlayer player = _player = AudioPlayer();
          await player.setReleaseMode(
            loop ? ReleaseMode.loop : ReleaseMode.stop,
          );
          if (_disposed || gen != _playGeneration) return;
          if (!loop && onComplete != null) {
            _completeSub = player.onPlayerComplete.listen((_) {
              if (!_disposed && gen == _playGeneration) {
                onComplete();
              }
            });
          }

          Source source;
          if (kIsWeb) {
            source = BytesSource(wavBytes!, mimeType: 'audio/wav');
          } else {
            final File? oldTemp = _activeProgTempFile;
            final File nextTemp = File(
              '${Directory.systemTemp.path}${Platform.pathSeparator}spellchord_prog_$gen.wav',
            );
            await nextTemp.writeAsBytes(wavBytes!, flush: true);
            _activeProgTempFile = nextTemp;
            if (oldTemp != null && oldTemp.path != nextTemp.path) {
              unawaited(oldTemp.delete().catchError((_) => oldTemp));
            }
            if (_disposed || gen != _playGeneration) return;
            source = DeviceFileSource(nextTemp.path, mimeType: 'audio/wav');
          }

          await player.play(source);
          if (!_disposed && gen == _playGeneration) {
            onStarted?.call();
          }
        } catch (_) {
          // Ignore platform audio errors if no audio device is available.
        }
      }),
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
    _playGeneration++;
    await _enqueuePlayerOp(() async {
      try {
        await _completeSub?.cancel();
        _completeSub = null;
      } catch (_) {}
      try {
        await _player?.stop();
      } catch (_) {}
      try {
        await _drumPlayer?.stop();
      } catch (_) {}
    });
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _playGeneration++;
    _completeSub?.cancel();
    _completeSub = null;
    final File? tempFile = _activeProgTempFile;
    _activeProgTempFile = null;
    if (tempFile != null) {
      unawaited(tempFile.delete().catchError((_) => tempFile));
    }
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
