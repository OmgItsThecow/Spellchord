import 'dart:math' as math;
import 'dart:typed_data';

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
    required this.swing,
    required this.tracks,
  });

  final String id;
  final String name;
  final CowdrumsKit recommendedKit;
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
      swing: 0.14,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|..x.|X...|....',
        CowdrumsVoice.rim: '....|X...|....|X...',
        CowdrumsVoice.chh: 'x.x.|x.x.|x.x.|x.x.',
      },
    ),
    CowdrumsGroove(
      id: 'pop_four_on_floor',
      name: 'Modern Pop Pulse',
      recommendedKit: CowdrumsKit.electronic,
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
      swing: 0.0,
      tracks: <CowdrumsVoice, String>{
        CowdrumsVoice.kick: 'X...|....|X.x.|....',
        CowdrumsVoice.snare: '....|X...|....|X...',
        CowdrumsVoice.chh: 'X.x.|X.x.|X.x.|X.x.',
      },
    ),
  ];

  static CowdrumsGroove grooveById(String id) {
    for (final CowdrumsGroove g in grooves) {
      if (g.id == id) return g;
    }
    return grooves.first;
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

    // Track open hi-hat active tail so CHH chokes OHH just like CowDrums.
    int? lastOhhStart;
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
    lastOhhStart = null;
    if (lastOhhStart != null) {} // ignore: dead_code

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

    // Soft-clip master drum bus just like CowDrums.
    for (int i = 0; i < totalSamples; i++) {
      final double x = mix[i];
      if (x.abs() > 0.0001) {
        mix[i] = _tanh(x * 1.05);
      }
    }
    return mix;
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
      map[voice] = kit == CowdrumsKit.lofi
          ? _applyLoFiFlavor(raw)
          : _normalizePeak(raw, 0.92);
    }
    return map;
  }

  static Float64List _synthKick(CowdrumsKit kit) {
    final double dur = switch (kit) {
      CowdrumsKit.tr808 => 0.72,
      CowdrumsKit.electronic => 0.48,
      CowdrumsKit.brush => 0.24,
      _ => 0.38,
    };
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random(1001 + kit.index);

    final double startFreq = switch (kit) {
      CowdrumsKit.tr808 => 145.0,
      CowdrumsKit.brush => 150.0,
      CowdrumsKit.electronic => 210.0,
      CowdrumsKit.latin => 160.0,
      CowdrumsKit.lofi => 155.0,
      _ => 185.0,
    };
    final double endFreq = switch (kit) {
      CowdrumsKit.tr808 => 41.0,
      CowdrumsKit.brush => 64.0,
      CowdrumsKit.electronic => 44.0,
      CowdrumsKit.latin => 58.0,
      CowdrumsKit.lofi => 50.0,
      _ => 52.0,
    };
    final double pitchDecay = kit == CowdrumsKit.tr808 ? 24.0 : 38.0;
    final double ampDecay = switch (kit) {
      CowdrumsKit.tr808 => 4.2,
      CowdrumsKit.brush => 14.0,
      CowdrumsKit.electronic => 6.8,
      _ => 9.5,
    };
    final double clickAmount = switch (kit) {
      CowdrumsKit.acoustic => 0.30,
      CowdrumsKit.tr808 => 0.14,
      CowdrumsKit.brush => 0.18,
      _ => 0.28,
    };
    final double drive = switch (kit) {
      CowdrumsKit.tr808 => 1.8,
      CowdrumsKit.electronic => 2.0,
      _ => 1.5,
    };

    double phase = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double freq = endFreq + (startFreq - endFreq) * math.exp(-t * pitchDecay);
      phase += 2.0 * math.pi * freq / sampleRate;
      final double body = math.sin(phase);
      final double env = math.exp(-t * ampDecay);
      final double clickEnv = math.exp(-t * 320.0);
      final double click = (math.sin(2.0 * math.pi * 1400.0 * t) * 0.6 +
              (rng.nextDouble() * 2.0 - 1.0) * 0.4) *
          clickEnv *
          clickAmount;
      out[i] = _tanh((body * env + click) * drive);
    }
    return out;
  }

  static Float64List _synthSnare(CowdrumsKit kit) {
    final double dur = kit == CowdrumsKit.brush ? 0.32 : 0.28;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random(2002 + kit.index);

    final double toneFreq = switch (kit) {
      CowdrumsKit.tr808 => 180.0,
      CowdrumsKit.brush => 230.0,
      CowdrumsKit.lofi => 175.0,
      _ => 190.0,
    };
    final double noiseDecay = switch (kit) {
      CowdrumsKit.tr808 => 16.0,
      CowdrumsKit.brush => 9.0,
      _ => 14.5,
    };
    final double toneMix = kit == CowdrumsKit.brush ? 0.22 : 0.55;
    final double noiseMix = kit == CowdrumsKit.brush ? 0.85 : 0.72;

    double hpPrev = 0.0;
    double hpOut = 0.0;
    double phase = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double f = toneFreq + 90.0 * math.exp(-t * 60.0);
      phase += 2.0 * math.pi * f / sampleRate;
      final double tone =
          (math.sin(phase) + 0.35 * math.sin(phase * 1.62)) * math.exp(-t * 24.0);

      final double white = rng.nextDouble() * 2.0 - 1.0;
      hpOut = 0.82 * (hpOut + white - hpPrev);
      hpPrev = white;

      final double nEnv = kit == CowdrumsKit.brush
          ? (1.0 - math.exp(-t * 140.0)) * math.exp(-t * noiseDecay)
          : math.exp(-t * noiseDecay);
      final double snap =
          math.exp(-t * 180.0) * (rng.nextDouble() * 2.0 - 1.0) * 0.35;
      out[i] = _tanh((tone * toneMix + hpOut * nEnv * noiseMix + snap) * 1.45);
    }
    return out;
  }

  static Float64List _synthRim(CowdrumsKit kit) {
    const double dur = 0.09;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random(3003 + kit.index);
    final double f1 = switch (kit) {
      CowdrumsKit.tr808 => 1680.0,
      CowdrumsKit.latin => 1850.0,
      _ => 1420.0,
    };
    final double f2 = f1 * 0.36;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double env = math.exp(-t * 82.0);
      final double body =
          math.sin(2.0 * math.pi * f1 * t) * 0.65 +
          math.sin(2.0 * math.pi * f2 * t) * 0.55;
      final double click =
          (rng.nextDouble() * 2.0 - 1.0) * math.exp(-t * 260.0) * 0.45;
      out[i] = _tanh((body * env + click) * 1.6);
    }
    return out;
  }

  static Float64List _synthClap(CowdrumsKit kit) {
    const double dur = 0.26;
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
      lp += 0.32 * (hp - lp);

      double env = 0.0;
      for (final double b in bursts) {
        if (t >= b) {
          env += math.exp(-(t - b) * 115.0) * 0.65;
        }
      }
      if (t >= 0.032) {
        env += math.exp(
              -(t - 0.032) * (kit == CowdrumsKit.tr808 ? 15.0 : 19.0),
            ) *
            0.55;
      }
      out[i] = _tanh(lp * env * 2.2);
    }
    return out;
  }

  static Float64List _synthHiHat(CowdrumsKit kit, {required bool open}) {
    final double dur = open
        ? (kit == CowdrumsKit.tr808 ? 0.52 : 0.42)
        : (kit == CowdrumsKit.tr808 ? 0.065 : 0.075);
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random((open ? 5100 : 5000) + kit.index);

    const List<double> ratios = <double>[
      205.3,
      304.4,
      369.6,
      522.7,
      540.0,
      800.0,
    ];
    final double decay = open
        ? (kit == CowdrumsKit.tr808 ? 7.5 : 9.0)
        : (kit == CowdrumsKit.tr808 ? 58.0 : 52.0);
    final double metallicWeight =
        (kit == CowdrumsKit.tr808 || kit == CowdrumsKit.electronic)
            ? 0.65
            : 0.38;

    double hp1 = 0.0;
    double prev1 = 0.0;
    double hp2 = 0.0;
    double prev2 = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      double metal = 0.0;
      for (final double f in ratios) {
        metal += math.sin(2.0 * math.pi * f * t) >= 0.0 ? 1.0 : -1.0;
      }
      metal /= ratios.length;
      final double noise = rng.nextDouble() * 2.0 - 1.0;
      final double raw = metal * metallicWeight + noise * (1.0 - metallicWeight);

      hp1 = 0.90 * (hp1 + raw - prev1);
      prev1 = raw;
      hp2 = 0.88 * (hp2 + hp1 - prev2);
      prev2 = hp1;

      out[i] = _tanh(hp2 * math.exp(-t * decay) * 1.8);
    }
    return out;
  }

  static Float64List _synthTom(CowdrumsKit kit, double baseFreq) {
    final double dur = kit == CowdrumsKit.latin ? 0.24 : 0.34;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng =
        math.Random(6000 + baseFreq.toInt() + kit.index);

    final double pitchDrop = kit == CowdrumsKit.latin ? 1.45 : 1.85;
    final double ampDecay = kit == CowdrumsKit.latin ? 13.5 : 9.2;
    double phase = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      final double freq =
          baseFreq + baseFreq * (pitchDrop - 1.0) * math.exp(-t * 28.0);
      phase += 2.0 * math.pi * freq / sampleRate;
      final double body = math.sin(phase) + 0.22 * math.sin(phase * 2.01);
      final double slap =
          (rng.nextDouble() * 2.0 - 1.0) * math.exp(-t * 160.0) * 0.22;
      final double env = math.exp(-t * ampDecay);
      out[i] = _tanh((body * env + slap) * 1.4);
    }
    return out;
  }

  static Float64List _synthCymbal(CowdrumsKit kit, {required bool ride}) {
    final double dur = ride ? 0.75 : 1.15;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    final math.Random rng = math.Random((ride ? 7100 : 7000) + kit.index);

    final List<double> freqs = ride
        ? const <double>[312.0, 487.0, 651.0, 912.0, 1340.0, 2240.0]
        : const <double>[240.0, 355.0, 498.0, 712.0, 1085.0, 1620.0];
    final double decay = ride ? 4.8 : 3.1;
    double hp = 0.0;
    double prev = 0.0;
    for (int i = 0; i < n; i++) {
      final double t = i / sampleRate;
      double metal = 0.0;
      for (final double f in freqs) {
        metal += math.sin(
          2.0 * math.pi * f * t + 1.4 * math.sin(2.0 * math.pi * (f * 1.41) * t),
        );
      }
      metal /= freqs.length;
      final double noise = rng.nextDouble() * 2.0 - 1.0;
      final double mix =
          ride ? (metal * 0.58 + noise * 0.42) : (metal * 0.35 + noise * 0.65);
      hp = 0.87 * (hp + mix - prev);
      prev = mix;

      final double ping = ride
          ? math.sin(2.0 * math.pi * 2850.0 * t) * math.exp(-t * 36.0) * 0.45
          : 0.0;
      final double attack = 1.0 - math.exp(-t * 240.0);
      final double env = attack * math.exp(-t * decay);
      out[i] = _tanh((hp * env + ping) * 1.25);
    }
    return out;
  }

  static Float64List _synthPerc(CowdrumsKit kit) {
    const double dur = 0.22;
    final int n = (sampleRate * dur).round();
    final Float64List out = Float64List(n);
    switch (kit) {
      case CowdrumsKit.latin:
        for (int i = 0; i < n; i++) {
          final double t = i / sampleRate;
          final double env = math.exp(-t * 55.0);
          final double sig = math.sin(2.0 * math.pi * 2520.0 * t) * 0.7 +
              math.sin(2.0 * math.pi * 3780.0 * t) * 0.3;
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
          hp = 0.88 * (hp + white - prev);
          prev = white;
          final double env =
              (1.0 - math.exp(-t * 120.0)) * math.exp(-t * 24.0);
          out[i] = hp * env * 1.3;
        }
        break;
      default:
        double lp = 0.0;
        for (int i = 0; i < n; i++) {
          final double t = i / sampleRate;
          final double s1 =
              math.sin(2.0 * math.pi * 545.0 * t) >= 0.0 ? 1.0 : -1.0;
          final double s2 =
              math.sin(2.0 * math.pi * 815.0 * t) >= 0.0 ? 1.0 : -1.0;
          final double raw = (s1 + s2) * 0.5;
          lp += 0.28 * (raw - lp);
          out[i] = _tanh(lp * math.exp(-t * 17.5) * 1.4);
        }
        break;
    }
    return out;
  }

  static Float64List _applyLoFiFlavor(Float64List samples) {
    final Float64List out = Float64List(samples.length);
    double lp = 0.0;
    double hold = 0.0;
    const double crushSteps = 28.0;
    for (int i = 0; i < samples.length; i++) {
      if (i.isEven) {
        hold = samples[i];
      }
      final double crushed = (hold * crushSteps + 0.5).floor() / crushSteps;
      lp += 0.38 * (crushed - lp);
      out[i] = lp;
    }
    return _normalizePeak(out, 0.90);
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

  static double _tanh(double x) {
    if (x > 8.0) return 1.0;
    if (x < -8.0) return -1.0;
    final double e2x = math.exp(2.0 * x);
    return (e2x - 1.0) / (e2x + 1.0);
  }
}
