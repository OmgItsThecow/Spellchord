import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

/// Drum kit timbres ported from CowDrums' `BuiltInKitSynthesizer`.
enum CowdrumsKit {
  room('Live Room Rock'),
  acoustic('Standard Studio'),
  tr808('TR-808 Classic'),
  brush('Jazz Brush'),
  lofi('Lo-Fi Warm'),
  latin('Latin Percussion'),
  electronic('Electronic');

  const CowdrumsKit(this.displayName);
  final String displayName;
}

/// 12-piece GM drum voices matching CowDrums' `DrumInstrument`.
enum CowdrumsVoice {
  kick,
  snare,
  rim,
  clap,
  chh,
  ohh,
  lowTom,
  midTom,
  highTom,
  crash,
  ride,
  perc,
}

/// Curated drum grooves ported directly from CowDrums' `PresetLibrary`.
class CowdrumsGroove {
  const CowdrumsGroove({
    required this.id,
    required this.name,
    required this.recommendedKit,
    required this.recommendedBpm,
    required this.swing,
    required this.tracks,
  });

  final String id;
  final String name;
  final CowdrumsKit recommendedKit;
  final int recommendedBpm;
  final double swing;
  final Map<CowdrumsVoice, String> tracks;

  static int velocityForChar(String ch) {
    switch (ch) {
      case 'g':
      case '1':
        return 1; // Soft / ghost
      case 'x':
      case '2':
        return 2; // Normal
      case 'X':
      case '3':
        return 3; // Accent
      default:
        return 0;
    }
  }

  static double gainForVelocity(int level) {
    switch (level) {
      case 1:
        return 0.36;
      case 2:
        return 0.72;
      case 3:
        return 1.0;
      default:
        return 0.0;
    }
  }

  /// Parses an ASCII track (ignoring spaces and `|`) into 16-step velocities.
  List<int> stepsFor(CowdrumsVoice voice) {
    final String? raw = tracks[voice];
    if (raw == null || raw.isEmpty) {
      return const <int>[];
    }
    final List<int> out = <int>[];
    for (int i = 0; i < raw.length; i++) {
      final String ch = raw[i];
      if (ch == ' ' || ch == '|') continue;
      out.add(velocityForChar(ch));
    }
    return out;
  }
}

/// Curated CowDrums grooves & synthesis engine running at [sampleRate] Hz.
class CowdrumsEngine {
  CowdrumsEngine._();

  static const int sampleRate = 22050;

  static const List<CowdrumsGroove> grooves = <CowdrumsGroove>[
    CowdrumsGroove(
      id: 'dreampop_lush',
      name: 'Lush Dream Pop',
      recommendedKit: CowdrumsKit.room,
      recommendedBpm: 90,
      swing: 0.0,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|..x.|X...|....',
        CowdrumsVoice.snare: '....|X...|....|X...',
        CowdrumsVoice.ride: 'x.x.|x.x.|x.x.|x.x.',
      },
    ),
    CowdrumsGroove(
      id: 'dreampop_cocteau',
      name: 'Cocteau 80s Dream Pop',
      recommendedKit: CowdrumsKit.tr808,
      recommendedBpm: 105,
      swing: 0.0,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|....|X..x|....',
        CowdrumsVoice.rim: '....|X...|....|X...',
        CowdrumsVoice.chh: 'x.x.|x.x.|x.x.|x.x.',
        CowdrumsVoice.ohh: '....|..x.|....|..x.',
      },
    ),
    CowdrumsGroove(
      id: 'dreampop_slowcore',
      name: 'Ethereal Slowcore',
      recommendedKit: CowdrumsKit.brush,
      recommendedBpm: 68,
      swing: 0.18,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|....|..x.|....',
        CowdrumsVoice.snare: '....|x...|....|x...',
        CowdrumsVoice.ride: 'x.g.|x.g.|x.g.|x.g.',
      },
    ),
    CowdrumsGroove(
      id: 'indiepop_bedroom',
      name: 'Bedroom Indie Pop',
      recommendedKit: CowdrumsKit.room,
      recommendedBpm: 104,
      swing: 0.18,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|..x.|X..x|....',
        CowdrumsVoice.rim: '....|X...|....|X...',
        CowdrumsVoice.snare: '....|...g|..g.|...g',
        CowdrumsVoice.chh: 'X.x.|x.x.|X.x.|x...',
        CowdrumsVoice.ohh: '....|....|....|..x.',
      },
    ),
    CowdrumsGroove(
      id: 'pop_four_on_floor',
      name: 'Modern Pop Pulse',
      recommendedKit: CowdrumsKit.electronic,
      recommendedBpm: 118,
      swing: 0.0,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|X...|X...|X...',
        CowdrumsVoice.snare: '....|x...|....|x...',
        CowdrumsVoice.clap: '....|X...|....|X...',
        CowdrumsVoice.chh: 'x.x.|x.x.|x.x.|x.x.',
        CowdrumsVoice.ohh: '..x.|....|..x.|....',
      },
    ),
    CowdrumsGroove(
      id: 'funk_neosoul_swung',
      name: 'Neo-Soul Dilla Swing',
      recommendedKit: CowdrumsKit.lofi,
      recommendedBpm: 84,
      swing: 0.42,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|...x|..X.|....',
        CowdrumsVoice.snare: '....|X...|....|X...',
        CowdrumsVoice.rim: '....|..g.|....|..g.',
        CowdrumsVoice.chh: 'x.x.|x.x.|x.x.|x.x.',
      },
    ),
    CowdrumsGroove(
      id: 'hiphop_boombap_90s',
      name: '90s Boom-Bap',
      recommendedKit: CowdrumsKit.lofi,
      recommendedBpm: 88,
      swing: 0.28,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|...x|..X.|.x..',
        CowdrumsVoice.snare: '....|X...|....|X...',
        CowdrumsVoice.chh: 'X.x.|X.x.|X.x.|X.x.',
      },
    ),
    CowdrumsGroove(
      id: 'latin_bossa_nova',
      name: 'Bossa Nova Classic',
      recommendedKit: CowdrumsKit.latin,
      recommendedBpm: 128,
      swing: 0.0,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X..x|X..x|X..x|X..x',
        CowdrumsVoice.rim: 'X..X|..X.|..X.|.X..',
        CowdrumsVoice.chh: 'x.x.|x.x.|x.x.|x.x.',
      },
    ),
    CowdrumsGroove(
      id: 'jazz_bebop_swing',
      name: 'Bebop Ride Swing',
      recommendedKit: CowdrumsKit.brush,
      recommendedBpm: 136,
      swing: 0.58,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'g...|....|g...|....',
        CowdrumsVoice.snare: '....|..g.|....|..g.',
        CowdrumsVoice.chh: '....|X...|....|X...',
        CowdrumsVoice.ride: 'X...|X..x|X...|X..x',
      },
    ),
    CowdrumsGroove(
      id: 'rock_classic_8th',
      name: 'Classic 8th Rock',
      recommendedKit: CowdrumsKit.room,
      recommendedBpm: 112,
      swing: 0.0,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|....|X.x.|....',
        CowdrumsVoice.snare: '....|X...|....|X...',
        CowdrumsVoice.chh: 'X.x.|X.x.|X.x.|X.x.',
      },
    ),
  ];

  static List<CowdrumsGroove> _loadedGrooves = grooves;
  static bool _presetsLoaded = false;

  static const Map<String, CowdrumsVoice> _voiceByJsonKey =
      <String, CowdrumsVoice>{
    'KICK': CowdrumsVoice.kick,
    'SNARE': CowdrumsVoice.snare,
    'RIM': CowdrumsVoice.rim,
    'CLAP': CowdrumsVoice.clap,
    'CHH': CowdrumsVoice.chh,
    'OHH': CowdrumsVoice.ohh,
    'LOW_TOM': CowdrumsVoice.lowTom,
    'MID_TOM': CowdrumsVoice.midTom,
    'HIGH_TOM': CowdrumsVoice.highTom,
    'CRASH': CowdrumsVoice.crash,
    'RIDE': CowdrumsVoice.ride,
    'PERC': CowdrumsVoice.perc,
  };

  static String _stepsToAscii(List<dynamic> steps) {
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < steps.length; i++) {
      if (i > 0 && i % 4 == 0) sb.write('|');
      final int v = (steps[i] as num?)?.toInt() ?? 0;
      if (v >= 3) {
        sb.write('X');
      } else if (v == 2) {
        sb.write('x');
      } else if (v == 1) {
        sb.write('g');
      } else {
        sb.write('.');
      }
    }
    return sb.toString();
  }

  /// Loads CowDrums' bundled `assets/presets.json` once at startup and overlays
  /// any matching groove IDs so CowDrums remains the single source of truth.
  static Future<void> loadPresetsFromAsset([
    String assetPath = 'assets/presets.json',
  ]) async {
    if (_presetsLoaded) return;
    try {
      final String raw = await rootBundle.loadString(assetPath);
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      final Map<String, Map<String, dynamic>> byId =
          <String, Map<String, dynamic>>{};
      for (final dynamic item in list) {
        if (item is Map<String, dynamic>) {
          final String? id = item['id'] as String?;
          if (id != null && id.isNotEmpty) {
            byId[id] = item;
          }
        }
      }
      _loadedGrooves = grooves.map((CowdrumsGroove fallback) {
        final Map<String, dynamic>? json = byId[fallback.id];
        if (json == null) return fallback;
        final Map<String, dynamic>? mainA =
            json['mainA'] as Map<String, dynamic>?;
        final Map<String, dynamic>? rows =
            mainA?['rows'] as Map<String, dynamic>?;
        if (rows == null || rows.isEmpty) return fallback;
        final Map<CowdrumsVoice, String> parsedTracks =
            <CowdrumsVoice, String>{};
        rows.forEach((String key, dynamic val) {
          final CowdrumsVoice? voice = _voiceByJsonKey[key];
          if (voice != null && val is List<dynamic>) {
            parsedTracks[voice] = _stepsToAscii(val);
          }
        });
        if (parsedTracks.isEmpty) return fallback;
        return CowdrumsGroove(
          id: fallback.id,
          name: (json['name'] as String?) ?? fallback.name,
          recommendedKit: fallback.recommendedKit,
          recommendedBpm:
              (json['bpm'] as num?)?.round() ?? fallback.recommendedBpm,
          swing: (json['swing'] as num?)?.toDouble() ?? fallback.swing,
          tracks: parsedTracks,
        );
      }).toList(growable: false);
      _presetsLoaded = true;
    } catch (_) {
      // Keep built-in fallback grooves if the asset cannot be loaded.
    }
  }

  /// Active list of CowDrums grooves including any `assets/presets.json` overlays.
  static List<CowdrumsGroove> get availableGrooves =>
      List<CowdrumsGroove>.unmodifiable(_loadedGrooves);

  static CowdrumsGroove grooveById(String id) {
    for (final CowdrumsGroove g in _loadedGrooves) {
      if (g.id == id) return g;
    }
    return _loadedGrooves.first;
  }

  /// Picks a stylistically fitting CowDrums groove for a Spellchord preset.
  static CowdrumsGroove autoGrooveForPreset(String? presetName) {
    switch (presetName) {
      case 'Dream Pop':
      case 'Lydian Dreamscape':
      case 'Cinematic Chromatic Mediant':
        return grooveById('dreampop_lush');
      case 'Pop Anthem + Minor iv':
      case 'Creep / Chromatic Major':
      case 'Canon / Pachelbel':
        return grooveById('indiepop_bedroom');
      case '50s / Soul Turnaround':
      case 'Neo-Soul Extended':
      case 'Dorian Funk Vamp':
      case 'Gospel Walk-Up':
        return grooveById('funk_neosoul_swung');
      case 'Royal Road (J-Pop)':
      case 'Epic Minor Axis':
      case 'City Pop / Backdoor':
        return grooveById('pop_four_on_floor');
      case 'Marusa (Just the Two of Us)':
        return grooveById('hiphop_boombap_90s');
      case 'Bossa Nova Turnaround':
      case 'Andalusian Cadence':
      case 'Phrygian Flamenco':
        return grooveById('latin_bossa_nova');
      case 'ii-V-I + Sec Dom':
      case 'Jazz Blues Turnaround':
      case 'Autumn Leaves Cycle':
        return grooveById('jazz_bebop_swing');
      case 'Mixolydian Classic Rock':
        return grooveById('rock_classic_8th');
      default:
        return grooveById('dreampop_lush');
    }
  }

  static final Map<CowdrumsKit, Map<CowdrumsVoice, Float64List>> _kitCache =
      <CowdrumsKit, Map<CowdrumsVoice, Float64List>>{};

  static Map<CowdrumsVoice, Float64List> _getKitSamples(CowdrumsKit kit) {
    return _kitCache.putIfAbsent(kit, () => _renderKit(kit));
  }

  /// Renders a bar of [groove] with [kit] at [bpm] and [beats] beats into
  /// [totalSamples] mono PCM samples (at [sampleRate]).
  static Float64List renderGrooveBar({
    required CowdrumsGroove groove,
    required CowdrumsKit kit,
    required int bpm,
    required int beats,
    required int totalSamples,
  }) {
    final Float64List mix = Float64List(totalSamples);
    if (totalSamples <= 0) return mix;

    final Map<CowdrumsVoice, Float64List> bank = _getKitSamples(kit);
    final int safeBpm = bpm.clamp(40, 240);
    final int totalSteps = beats.clamp(1, 128) * 4;
    final double baseStepSec = 15.0 / safeBpm;
    final double swingDelaySec =
        (groove.swing.clamp(0.0, 0.70) * 0.45) * baseStepSec;

    // Pre-parse step patterns for each active voice in the groove.
    final Map<CowdrumsVoice, List<int>> parsedTracks =
        <CowdrumsVoice, List<int>>{};
    for (final CowdrumsVoice v in CowdrumsVoice.values) {
      final List<int> steps = groove.stepsFor(v);
      if (steps.isNotEmpty) {
        parsedTracks[v] = steps;
      }
    }

    final List<int> stepStarts = List<int>.generate(totalSteps, (int step) {
      final double sec =
          step * baseStepSec + (step.isOdd ? swingDelaySec : 0.0);
      return (sec * sampleRate).round();
    });

    // Compute CHH choke cutoffs so OHH cleanly stops when CHH hits later.
    final List<int>? chhSteps = parsedTracks[CowdrumsVoice.chh];
    final List<int>? ohhSteps = parsedTracks[CowdrumsVoice.ohh];
    final Map<int, int> ohhCutoffByStep = <int, int>{};
    if (chhSteps != null && ohhSteps != null) {
      for (int s = 0; s < totalSteps; s++) {
        final int ohhVel = ohhSteps[s % ohhSteps.length];
        if (ohhVel <= 0) continue;
        for (int next = s + 1; next < totalSteps; next++) {
          if (chhSteps[next % chhSteps.length] > 0) {
            ohhCutoffByStep[s] = stepStarts[next];
            break;
          }
        }
      }
    }

    for (final MapEntry<CowdrumsVoice, List<int>> entry
        in parsedTracks.entries) {
      final CowdrumsVoice voice = entry.key;
      final List<int> steps = entry.value;
      final Float64List sample = bank[voice]!;

      for (int s = 0; s < totalSteps; s++) {
        final int vel = steps[s % steps.length];
        if (vel <= 0) continue;
        final double gain = CowdrumsGroove.gainForVelocity(vel);
        final int start = stepStarts[s];
        if (start >= totalSamples) continue;

        int end = math.min(totalSamples, start + sample.length);
        if (voice == CowdrumsVoice.ohh && ohhCutoffByStep.containsKey(s)) {
          end = math.min(end, ohhCutoffByStep[s]! + 88);
        }

        for (int i = start; i < end; i++) {
          double env = 1.0;
          if (voice == CowdrumsVoice.ohh &&
              ohhCutoffByStep.containsKey(s) &&
              i > ohhCutoffByStep[s]!) {
            final int chokeEnd = ohhCutoffByStep[s]! + 88;
            env = ((chokeEnd - i) / 88.0).clamp(0.0, 1.0);
          }
          mix[i] += sample[i - start] * gain * env;
        }
      }
    }

    // Transparent soft-knee headroom limiter so simultaneous drum hits never clip.
    for (int i = 0; i < totalSamples; i++) {
      final double x = mix[i];
      if (x.abs() > 0.82) {
        mix[i] = _softLimit(x, threshold: 0.82);
      }
    }
    return mix;
  }

  static double _targetPeakForVoice(CowdrumsVoice voice) {
    return switch (voice) {
      CowdrumsVoice.kick => 0.92,
      CowdrumsVoice.snare => 0.82,
      CowdrumsVoice.clap => 0.72,
      CowdrumsVoice.lowTom => 0.72,
      CowdrumsVoice.midTom => 0.68,
      CowdrumsVoice.highTom => 0.65,
      CowdrumsVoice.rim => 0.54,
      CowdrumsVoice.perc => 0.48,
      CowdrumsVoice.crash => 0.42,
      CowdrumsVoice.ride => 0.38,
      CowdrumsVoice.ohh => 0.34,
      CowdrumsVoice.chh => 0.26,
    };
  }

  static Map<CowdrumsVoice, Float64List> _renderKit(CowdrumsKit kit) {
    final Map<CowdrumsVoice, Float64List> map =
        <CowdrumsVoice, Float64List>{};
    for (final CowdrumsVoice voice in CowdrumsVoice.values) {
      final Float64List raw = switch (voice) {
        CowdrumsVoice.kick => _synthKick(kit),
        CowdrumsVoice.snare => _synthSnare(kit),
        CowdrumsVoice.rim => _synthRim(kit),
        CowdrumsVoice.clap => _synthClap(kit),
        CowdrumsVoice.chh => _synthHiHat(kit, open: false),
        CowdrumsVoice.ohh => _synthHiHat(kit, open: true),
        CowdrumsVoice.lowTom => _synthTom(
            kit,
            kit == CowdrumsKit.latin
                ? 175.0
                : (kit == CowdrumsKit.tr808 ? 92.0 : 88.0),
          ),
        CowdrumsVoice.midTom => _synthTom(
            kit,
            kit == CowdrumsKit.latin
                ? 240.0
                : (kit == CowdrumsKit.tr808 ? 132.0 : 125.0),
          ),
        CowdrumsVoice.highTom => _synthTom(
            kit,
            kit == CowdrumsKit.latin
                ? 320.0
                : (kit == CowdrumsKit.tr808 ? 185.0 : 175.0),
          ),
        CowdrumsVoice.crash => _synthCymbal(kit, ride: false),
        CowdrumsVoice.ride => _synthCymbal(kit, ride: true),
        CowdrumsVoice.perc => _synthPerc(kit),
      };
      final double targetPeak = _targetPeakForVoice(voice);
      map[voice] = kit == CowdrumsKit.lofi
          ? _applyLoFiFlavor(raw, targetPeak: targetPeak)
          : _normalizePeak(raw, targetPeak);
    }
    return map;
  }

  static Float64List _synthKick(CowdrumsKit kit) {
    final double dur = switch (kit) {
      CowdrumsKit.tr808 => 0.65,
      CowdrumsKit.electronic => 0.45,
      CowdrumsKit.brush => 0.25,
      _ => 0.38,
    };
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);

    final double startFreq = switch (kit) {
      CowdrumsKit.tr808 => 140.0,
      CowdrumsKit.brush => 140.0,
      CowdrumsKit.electronic => 185.0,
      CowdrumsKit.latin => 155.0,
      CowdrumsKit.lofi => 145.0,
      _ => 170.0,
    };
    final double endFreq = switch (kit) {
      CowdrumsKit.tr808 => 46.0,
      CowdrumsKit.brush => 64.0,
      CowdrumsKit.electronic => 50.0,
      CowdrumsKit.latin => 62.0,
      CowdrumsKit.lofi => 54.0,
      _ => 56.0,
    };
    final double pitchDecay = kit == CowdrumsKit.tr808 ? 24.0 : 34.0;
    final double ampDecay = switch (kit) {
      CowdrumsKit.tr808 => 4.2,
      CowdrumsKit.brush => 12.5,
      CowdrumsKit.electronic => 6.2,
      _ => 8.2,
    };
    final double clickAmount = switch (kit) {
      CowdrumsKit.acoustic => 0.20,
      CowdrumsKit.tr808 => 0.12,
      CowdrumsKit.brush => 0.10,
      _ => 0.18,
    };

    double phase = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double freq =
          endFreq + (startFreq - endFreq) * math.exp(-t * pitchDecay);
      phase += 2.0 * math.pi * freq / sampleRate;
      final double attack = t < 0.002 ? t / 0.002 : 1.0;
      // Fundamental + warm 2nd/3rd harmonics so the kick has weight on small speakers too.
      final double body = (math.sin(phase) +
              0.26 * math.sin(phase * 2.0) * math.exp(-t * 14.0) +
              0.09 * math.sin(phase * 3.0) * math.exp(-t * 22.0)) *
          attack;
      final double env = math.exp(-t * ampDecay);
      final double punch = math.sin(2.0 * math.pi * 105.0 * t) *
          math.exp(-t * 38.0) *
          0.22;
      final double click = math.sin(2.0 * math.pi * 760.0 * t) *
          math.exp(-t * 260.0) *
          clickAmount;
      out[i] = _tanh((body * env + punch + click) * 1.25);
    }
    return out;
  }

  static Float64List _synthSnare(CowdrumsKit kit) {
    final double dur = kit == CowdrumsKit.brush ? 0.30 : 0.26;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random(2002 + kit.index);

    final double toneFreq = switch (kit) {
      CowdrumsKit.tr808 => 185.0,
      CowdrumsKit.brush => 210.0,
      CowdrumsKit.lofi => 176.0,
      _ => 192.0,
    };
    final double noiseDecay = switch (kit) {
      CowdrumsKit.tr808 => 15.0,
      CowdrumsKit.brush => 9.5,
      _ => 13.5,
    };
    final double toneMix = kit == CowdrumsKit.brush ? 0.24 : 0.56;
    final double noiseMix = kit == CowdrumsKit.brush ? 0.80 : 0.68;

    double hpPrev = 0.0;
    double hpOut = 0.0;
    double lpOut = 0.0;
    double phase = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double f = toneFreq + 85.0 * math.exp(-t * 58.0);
      phase += 2.0 * math.pi * f / sampleRate;
      final double tone =
          (math.sin(phase) + 0.32 * math.sin(phase * 1.58)) * math.exp(-t * 20.0);

      final double white = rng.nextDouble() * 2.0 - 1.0;
      hpOut = 0.80 * (hpOut + white - hpPrev);
      hpPrev = white;
      lpOut += 0.62 * (hpOut - lpOut);

      final double nEnv = kit == CowdrumsKit.brush
          ? (1.0 - math.exp(-t * 140.0)) * math.exp(-t * noiseDecay)
          : math.exp(-t * noiseDecay);
      final double snap = math.exp(-t * 170.0) * lpOut * 0.28;
      out[i] = _tanh((tone * toneMix + lpOut * nEnv * noiseMix + snap) * 1.22);
    }
    return out;
  }

  static Float64List _synthRim(CowdrumsKit kit) {
    const double dur = 0.075;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final double f1 = switch (kit) {
      CowdrumsKit.tr808 => 1480.0,
      CowdrumsKit.latin => 1620.0,
      _ => 1260.0,
    };
    final double f2 = f1 * 0.38;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double env = math.exp(-t * 92.0);
      final double body =
          math.sin(2.0 * math.pi * f1 * t) * 0.55 +
          math.sin(2.0 * math.pi * f2 * t) * 0.45;
      out[i] = body * env;
    }
    return out;
  }

  static Float64List _synthClap(CowdrumsKit kit) {
    const double dur = 0.24;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random(4004 + kit.index);
    const List<double> bursts = <double>[0.0, 0.011, 0.022, 0.034];
    double lp = 0.0;
    double hp = 0.0;
    double prev = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double white = rng.nextDouble() * 2.0 - 1.0;
      hp = 0.78 * (hp + white - prev);
      prev = white;
      lp += 0.34 * (hp - lp);

      double env = 0.0;
      for (final double b in bursts) {
        if (t >= b) {
          env += math.exp(-(t - b) * 125.0) * 0.52;
        }
      }
      if (t >= 0.032) {
        env += math.exp(
              -(t - 0.032) * (kit == CowdrumsKit.tr808 ? 16.0 : 20.0),
            ) *
            0.48;
      }
      out[i] = _softLimit(lp * env * 1.35, threshold: 0.85);
    }
    return out;
  }

  static Float64List _synthHiHat(CowdrumsKit kit, {required bool open}) {
    final double dur = open
        ? (kit == CowdrumsKit.tr808 ? 0.44 : 0.36)
        : (kit == CowdrumsKit.tr808 ? 0.055 : 0.065);
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random((open ? 5100 : 5000) + kit.index);

    const List<double> partials = <double>[5120.0, 6840.0, 8450.0, 9910.0];
    final double decay = open
        ? (kit == CowdrumsKit.tr808 ? 8.5 : 10.5)
        : (kit == CowdrumsKit.tr808 ? 64.0 : 58.0);
    final double metallicWeight =
        (kit == CowdrumsKit.tr808 || kit == CowdrumsKit.electronic)
            ? 0.24
            : 0.10;

    double hp1 = 0.0;
    double prev1 = 0.0;
    double hp2 = 0.0;
    double prev2 = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      double metal = 0.0;
      for (final double f in partials) {
        metal += math.sin(2.0 * math.pi * f * t);
      }
      metal /= partials.length;
      final double noise = rng.nextDouble() * 2.0 - 1.0;

      hp1 = 0.62 * (hp1 + noise - prev1);
      prev1 = noise;
      hp2 = 0.58 * (hp2 + hp1 - prev2);
      prev2 = hp1;

      final double raw = hp2 * (1.0 - metallicWeight) + metal * metallicWeight;
      final double attack = t < 0.0015 ? t / 0.0015 : 1.0;
      out[i] = raw * attack * math.exp(-t * decay);
    }
    return out;
  }

  static Float64List _synthTom(CowdrumsKit kit, double baseFreq) {
    final double dur = kit == CowdrumsKit.latin ? 0.22 : 0.30;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng =
        math.Random(6000 + baseFreq.toInt() + kit.index);

    final double pitchDrop = kit == CowdrumsKit.latin ? 1.40 : 1.75;
    final double ampDecay = kit == CowdrumsKit.latin ? 14.0 : 10.0;
    double phase = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double freq =
          baseFreq + baseFreq * (pitchDrop - 1.0) * math.exp(-t * 30.0);
      phase += 2.0 * math.pi * freq / sampleRate;
      final double body = math.sin(phase) + 0.16 * math.sin(phase * 2.01);
      final double slap =
          (rng.nextDouble() * 2.0 - 1.0) * math.exp(-t * 170.0) * 0.14;
      final double env = math.exp(-t * ampDecay);
      out[i] = body * env + slap;
    }
    return out;
  }

  static Float64List _synthCymbal(CowdrumsKit kit, {required bool ride}) {
    final double dur = ride ? 0.65 : 0.95;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random((ride ? 7100 : 7000) + kit.index);

    final List<double> freqs = ride
        ? const <double>[2850.0, 4120.0, 5680.0, 7420.0]
        : const <double>[2420.0, 3580.0, 5140.0, 7180.0];
    final double decay = ride ? 5.2 : 3.4;
    double hp = 0.0;
    double prev = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      double metal = 0.0;
      for (final double f in freqs) {
        metal += math.sin(2.0 * math.pi * f * t);
      }
      metal /= freqs.length;
      final double noise = rng.nextDouble() * 2.0 - 1.0;
      hp = 0.68 * (hp + noise - prev);
      prev = noise;

      final double mix =
          ride ? (metal * 0.30 + hp * 0.70) : (metal * 0.18 + hp * 0.82);
      final double ping = ride
          ? math.sin(2.0 * math.pi * 2850.0 * t) * math.exp(-t * 38.0) * 0.25
          : 0.0;
      final double attack = 1.0 - math.exp(-t * 240.0);
      final double env = attack * math.exp(-t * decay);
      out[i] = mix * env + ping;
    }
    return out;
  }

  static Float64List _synthPerc(CowdrumsKit kit) {
    const double dur = 0.20;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    switch (kit) {
      case CowdrumsKit.latin:
        for (int i = 0; i < n; i++) {
          final double t = i / sampleRate;
          final double env = math.exp(-t * 58.0);
          final double sig = math.sin(2.0 * math.pi * 2420.0 * t) * 0.7 +
              math.sin(2.0 * math.pi * 3630.0 * t) * 0.3;
          out[i] = sig * env;
        }
        break;
      case CowdrumsKit.brush:
      case CowdrumsKit.lofi:
        final math.Random rng = math.Random(8008 + kit.index);
        double hp = 0.0;
        double prev = 0.0;
        for (int i = 0; i < n; i++) {
          final double t = i / sampleRate;
          final double white = rng.nextDouble() * 2.0 - 1.0;
          hp = 0.72 * (hp + white - prev);
          prev = white;
          final double env =
              (1.0 - math.exp(-t * 120.0)) * math.exp(-t * 26.0);
          out[i] = hp * env;
        }
        break;
      default:
        for (int i = 0; i < n; i++) {
          final double t = i / sampleRate;
          final double sig = math.sin(2.0 * math.pi * 545.0 * t) * 0.65 +
              math.sin(2.0 * math.pi * 815.0 * t) * 0.35;
          out[i] = sig * math.exp(-t * 18.5);
        }
        break;
    }
    return out;
  }

  static Float64List _applyLoFiFlavor(
    Float64List samples, {
    required double targetPeak,
  }) {
    final Float64List out = Float64List(samples.length);
    double lp = 0.0;
    for (int i = 0; i < samples.length; i++) {
      // Warm vintage tape low-pass without harsh 5-bit quantization noise.
      lp += 0.28 * (samples[i] - lp);
      out[i] = lp;
    }
    return _normalizePeak(out, targetPeak);
  }

  static Float64List _normalizePeak(Float64List samples, double targetPeak) {
    double maxAbs = 0.0;
    for (int i = 0; i < samples.length; i++) {
      final double a = samples[i].abs();
      if (a > maxAbs) maxAbs = a;
    }
    if (maxAbs < 1e-6) return samples;
    final double scale = targetPeak / maxAbs;
    final Float64List out = Float64List(samples.length);
    for (int i = 0; i < samples.length; i++) {
      out[i] = samples[i] * scale;
    }
    return out;
  }

  static double _softLimit(double x, {double threshold = 0.85}) {
    final double absX = x.abs();
    if (absX <= threshold) return x;
    final double excess = absX - threshold;
    final double headroom = 1.0 - threshold;
    final double compressed = threshold + headroom * _tanh(excess / headroom);
    return x < 0.0 ? -compressed : compressed;
  }

  static double _tanh(double x) {
    if (x > 8.0) return 1.0;
    if (x < -8.0) return -1.0;
    final double e2x = math.exp(2.0 * x);
    return (e2x - 1.0) / (e2x + 1.0);
  }
}
