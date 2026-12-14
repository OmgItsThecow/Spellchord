import 'dart:math' as math;
import 'dart:typed_data';

import 'cowdrums_engine.dart';
import 'guitar_sample_bank.dart';

/// Instrument timbre for real-time in-memory chord synthesis.
enum SynthInstrument {
  piano,
  guitar,
}

/// Playback note-ordering style when arpeggio mode is enabled.
enum ArpeggioPattern {
  up,
  down,
  upDown,
  downUp,
  upUp,
  downDown,
  random,
}

/// Pure-Dart in-memory PCM WAV synthesizer for piano and sample-based electric
/// guitar chords with dream-pop effects (filter, phaser, chorus, flanger, reverb).
class ChordSynthesizer {
  ChordSynthesizer._();

  static const int sampleRate = 22050;

  /// Converts a MIDI note number [0..127] to frequency in Hz (A4 = 440 Hz).
  static double midiToFrequency(int midi) {
    return 440.0 * math.pow(2.0, (midi - 69) / 12.0);
  }

  /// Synthesizes [midiNotes] using the requested [instrument] and returns a
  /// complete 16-bit mono RIFF/WAV byte buffer ready for playback.
  ///
  /// When [instrument] is [SynthInstrument.guitar], uses [guitarSamples] (or
  /// [GuitarSampleBank.instance.samples] if loaded) and processes the mixed
  /// chord through a warm dream-pop pedalboard chain (vintage filter, phaser,
  /// chorus, subtle flanger, and dark plate reverb).
  /// Returns the inter-note arpeggio step duration in seconds for [bpm]
  /// (16th-note subdivision: 15.0 / bpm).
  static double arpeggioStepSecForBpm(int bpm) {
    final int safeBpm = bpm.clamp(40, 240);
    return 15.0 / safeBpm;
  }

  static Uint8List synthesizeChordWav({
    required List<int> midiNotes,
    required SynthInstrument instrument,
    Map<int, Float64List>? guitarSamples,
    bool arpeggio = false,
    ArpeggioPattern arpeggioPattern = ArpeggioPattern.up,
    int bpm = 90,
    int beats = 4,
    CowdrumsGroove? drumGroove,
    CowdrumsKit drumKit = CowdrumsKit.room,
    double drumVolume = 0.72,
    bool lowMemoryMode = false,
  }) {
    if (midiNotes.isEmpty) {
      return encodeWavPcm16(Float64List(0), sampleRate);
    }
    final double? minBarSec = drumGroove != null
        ? (60.0 / bpm.clamp(40, 240)) * beats.clamp(1, 8) + 0.12
        : null;
    final List<int> sorted = List<int>.from(midiNotes)..sort();
    final List<int> ordered = arpeggio
        ? _orderNotesForArpeggio(sorted, arpeggioPattern, beats: beats)
        : sorted;
    final Float64List samples = instrument == SynthInstrument.piano
        ? _synthesizePiano(
            ordered,
            arpeggio: arpeggio,
            bpm: bpm,
            minDurationSec: minBarSec,
            lowMemoryMode: lowMemoryMode,
          )
        : _synthesizeElectricGuitar(
            ordered,
            guitarSamples ?? GuitarSampleBank.instance.samples,
            arpeggio: arpeggio,
            bpm: bpm,
            minDurationSec: minBarSec,
            lowMemoryMode: lowMemoryMode,
          );

    if (drumGroove != null && drumVolume > 0.001) {
      final Float64List drums = CowdrumsEngine.renderGrooveBar(
        groove: drumGroove,
        kit: drumKit,
        bpm: bpm,
        beats: beats,
        totalSamples: samples.length,
      );
      _mixDrumsCleanly(samples, drums, drumVolume, tailFadeSamples: 660);
    }

    return encodeWavPcm16(samples, sampleRate);
  }

  /// Synthesizes an entire chord progression into a single continuous,
  /// sample-accurate 16-bit mono RIFF/WAV buffer so chord changes, arpeggios,
  /// FX tails, and optional CowDrums accompaniment stay 100% locked in tempo
  /// with zero gaps or drift.
  static Uint8List synthesizeProgressionWav({
    required List<List<int>> chordMidiNotes,
    required List<int> chordBeats,
    required SynthInstrument instrument,
    Map<int, Float64List>? guitarSamples,
    bool arpeggio = false,
    ArpeggioPattern arpeggioPattern = ArpeggioPattern.up,
    int bpm = 90,
    CowdrumsGroove? drumGroove,
    CowdrumsKit drumKit = CowdrumsKit.room,
    double drumVolume = 0.72,
    bool lowMemoryMode = false,
    bool loop = false,
  }) {
    if (chordMidiNotes.isEmpty) {
      return encodeWavPcm16(Float64List(0), sampleRate);
    }

    final int safeBpm = bpm.clamp(40, 240);
    final double secPerBeat = 60.0 / safeBpm;
    final List<int> beatOffsets = <int>[];
    int totalBeats = 0;
    for (int i = 0; i < chordMidiNotes.length; i++) {
      beatOffsets.add(totalBeats);
      final int b = (i < chordBeats.length ? chordBeats[i] : 4).clamp(1, 8);
      totalBeats += b;
    }

    final int loopSamples = (totalBeats * secPerBeat * sampleRate).round();
    if (loopSamples <= 0) {
      return encodeWavPcm16(Float64List(0), sampleRate);
    }
    final int tailSamples = loop ? 0 : (sampleRate * 1.15).round();
    final int totalSamples = loopSamples + tailSamples;
    final Float64List dryMix = Float64List(totalSamples);
    final Map<int, Float64List> bank =
        guitarSamples ?? GuitarSampleBank.instance.samples;

    for (int i = 0; i < chordMidiNotes.length; i++) {
      final List<int> rawNotes = chordMidiNotes[i];
      if (rawNotes.isEmpty) continue;
      final int beats = (i < chordBeats.length ? chordBeats[i] : 4).clamp(1, 8);
      final int startSample =
          (beatOffsets[i] * secPerBeat * sampleRate).round();
      final double chordDurSec = beats * secPerBeat + (arpeggio ? 0.45 : 0.75);
      final int chordSamples = (chordDurSec * sampleRate).round();

      final List<int> sorted = List<int>.from(rawNotes)..sort();
      final List<int> ordered = arpeggio
          ? _orderNotesForArpeggio(sorted, arpeggioPattern, beats: beats)
          : sorted;

      final Float64List chordDry = instrument == SynthInstrument.piano
          ? _renderPianoDry(
              ordered,
              totalSamples: chordSamples,
              arpeggio: arpeggio,
              bpm: safeBpm,
              lowMemoryMode: lowMemoryMode,
            )
          : (bank.isNotEmpty
              ? _mixSampledGuitar(
                  ordered,
                  bank,
                  chordSamples,
                  arpeggio: arpeggio,
                  bpm: safeBpm,
                )
              : _mixFallbackElectricGuitar(
                  ordered,
                  chordSamples,
                  arpeggio: arpeggio,
                  bpm: safeBpm,
                ));

      final int copyEnd = math.min(totalSamples, startSample + chordDry.length);
      for (int s = startSample; s < copyEnd; s++) {
        dryMix[s] += chordDry[s - startSample];
      }
    }

    final Float64List wetMix = lowMemoryMode
        ? dryMix
        : (instrument == SynthInstrument.piano
            ? _applyLoFiDreamPopPianoFx(dryMix)
            : _applyDreamPopGuitarFx(dryMix));
    _normalizeAndFadeTail(wetMix, loop ? 220 : 2205);

    if (drumGroove != null && drumVolume > 0.001) {
      final Float64List drums = CowdrumsEngine.renderGrooveBar(
        groove: drumGroove,
        kit: drumKit,
        bpm: safeBpm,
        beats: totalBeats,
        totalSamples: totalSamples,
      );
      _mixDrumsCleanly(
        wetMix,
        drums,
        drumVolume,
        tailFadeSamples: loop ? 220 : 660,
      );
    }

    return encodeWavPcm16(wetMix, sampleRate);
  }

  static Float64List _renderPianoDry(
    List<int> notes, {
    required int totalSamples,
    required bool arpeggio,
    required int bpm,
    required bool lowMemoryMode,
  }) {
    final double rollStepSec =
        arpeggio ? arpeggioStepSecForBpm(bpm) : 0.009;
    final Float64List dryMix = Float64List(totalSamples);
    final List<double> harmonics = lowMemoryMode
        ? const <double>[1.0, 0.36, 0.16]
        : const <double>[1.0, 0.36, 0.16, 0.07, 0.03];
    const int attackSamples = 264;
    final int lastIdx = math.max(1, notes.length - 1);

    for (int nIdx = 0; nIdx < notes.length; nIdx++) {
      final int midi = notes[nIdx];
      final double freq = midiToFrequency(midi);
      final int startSample = (nIdx * rollStepSec * sampleRate).round();
      final double baseDecay = arpeggio
          ? 2.6 + (midi - 48).clamp(0, 48) * 0.025
          : 1.55 + (midi - 48).clamp(0, 48) * 0.025;
      final double voiceGain = arpeggio ? 1.0 : 1.0 - 0.10 * (nIdx / lastIdx);

      for (int i = startSample; i < totalSamples; i++) {
        final int dt = i - startSample;
        final double t = dt / sampleRate;
        final double attack = dt < attackSamples
            ? 0.5 * (1.0 - math.cos(math.pi * dt / attackSamples))
            : 1.0;

        double sample = 0.0;
        for (int h = 0; h < harmonics.length; h++) {
          final double hFreq = freq * (h + 1);
          if (hFreq >= sampleRate * 0.45) {
            break;
          }
          final double hDecay = baseDecay + h * 1.35;
          sample += harmonics[h] *
              math.exp(-t * hDecay) *
              math.sin(2.0 * math.pi * hFreq * t);
        }

        dryMix[i] += sample * attack * voiceGain;
      }
    }
    return dryMix;
  }

  static List<int> _orderNotesForArpeggio(
    List<int> sortedNotes,
    ArpeggioPattern pattern, {
    int beats = 4,
  }) {
    final int totalSteps = beats.clamp(1, 8) * 4; // 16th notes across the bar
    if (sortedNotes.length <= 1) {
      return List<int>.filled(totalSteps, sortedNotes.first, growable: false);
    }

    if (pattern == ArpeggioPattern.random) {
      final math.Random rng = math.Random();
      final List<int> result = <int>[];
      int? prev;
      for (int i = 0; i < totalSteps; i++) {
        int next = sortedNotes[rng.nextInt(sortedNotes.length)];
        if (next == prev && sortedNotes.length > 1) {
          next = sortedNotes[(sortedNotes.indexOf(next) + 1) % sortedNotes.length];
        }
        result.add(next);
        prev = next;
      }
      return result;
    }

    final List<int> cycle;
    switch (pattern) {
      case ArpeggioPattern.up:
      case ArpeggioPattern.upUp:
        cycle = sortedNotes;
        break;
      case ArpeggioPattern.down:
      case ArpeggioPattern.downDown:
        cycle = sortedNotes.reversed.toList(growable: false);
        break;
      case ArpeggioPattern.upDown:
        cycle = sortedNotes.length == 2
            ? sortedNotes
            : <int>[
                ...sortedNotes,
                ...sortedNotes.sublist(1, sortedNotes.length - 1).reversed,
              ];
        break;
      case ArpeggioPattern.downUp:
        final List<int> desc = sortedNotes.reversed.toList(growable: false);
        cycle = desc.length == 2
            ? desc
            : <int>[
                ...desc,
                ...desc.sublist(1, desc.length - 1).reversed,
              ];
        break;
      case ArpeggioPattern.random:
        cycle = sortedNotes;
        break;
    }

    return List<int>.generate(
      totalSteps,
      (int i) => cycle[i % cycle.length],
      growable: false,
    );
  }

  static Float64List _synthesizePiano(
    List<int> notes, {
    bool arpeggio = false,
    int bpm = 90,
    double? minDurationSec,
    bool lowMemoryMode = false,
  }) {
    final double rollStepSec =
        arpeggio ? arpeggioStepSecForBpm(bpm) : 0.009;
    final double baseDur = arpeggio
        ? math.max(2.15, (notes.length - 1) * rollStepSec + 0.85)
        : 2.15;
    final double durationSec =
        minDurationSec != null ? math.max(baseDur, minDurationSec) : baseDur;
    final int totalSamples = (sampleRate * durationSec).round();
    final Float64List dryMix = Float64List(totalSamples);

    // Warm felt / vintage electric piano harmonic profile.
    final List<double> harmonics = lowMemoryMode
        ? const <double>[1.0, 0.36, 0.16]
        : const <double>[1.0, 0.36, 0.16, 0.07, 0.03];
    const int attackSamples = 264; // ~12 ms soft felt hammer attack
    const int tailFadeSamples = 2205; // ~100 ms smooth fade-out
    final int lastIdx = math.max(1, notes.length - 1);

    for (int nIdx = 0; nIdx < notes.length; nIdx++) {
      final int midi = notes[nIdx];
      final double freq = midiToFrequency(midi);
      final int startSample = (nIdx * rollStepSec * sampleRate).round();
      final double baseDecay = arpeggio
          ? 2.6 + (midi - 48).clamp(0, 48) * 0.025
          : 1.55 + (midi - 48).clamp(0, 48) * 0.025;
      // Gently tame uppermost notes in block chords; keep arpeggio steps even.
      final double voiceGain = arpeggio ? 1.0 : 1.0 - 0.10 * (nIdx / lastIdx);

      for (int i = startSample; i < totalSamples; i++) {
        final int dt = i - startSample;
        final double t = dt / sampleRate;
        final double attack = dt < attackSamples
            ? 0.5 * (1.0 - math.cos(math.pi * dt / attackSamples))
            : 1.0;

        double sample = 0.0;
        for (int h = 0; h < harmonics.length; h++) {
          final double hFreq = freq * (h + 1);
          if (hFreq >= sampleRate * 0.45) {
            break;
          }
          final double hDecay = baseDecay + h * 1.35;
          sample += harmonics[h] *
              math.exp(-t * hDecay) *
              math.sin(2.0 * math.pi * hFreq * t);
        }

        dryMix[i] += sample * attack * voiceGain;
      }
    }

    final Float64List wetMix =
        lowMemoryMode ? dryMix : _applyLoFiDreamPopPianoFx(dryMix);
    _normalizeAndFadeTail(wetMix, tailFadeSamples);
    return wetMix;
  }

  /// Dream-pop / lo-fi tape pedalboard chain for piano:
  /// 1. Warm tape saturation + 65 Hz HPF + 1.95 kHz vintage low-pass filter
  /// 2. Analog tape wow & flutter (gentle nostalgic pitch drift) + warm chorus
  /// 3. Dark velvety plate/room reverb + silky post-FX tone smoothing
  static Float64List _applyLoFiDreamPopPianoFx(Float64List input) {
    final int n = input.length;
    if (n == 0) {
      return input;
    }

    double dryPeak = 0.0;
    for (int i = 0; i < n; i++) {
      final double a = input[i].abs();
      if (a > dryPeak) {
        dryPeak = a;
      }
    }
    final double dryScale = dryPeak > 1e-6 ? 0.85 / dryPeak : 1.0;

    // --- 1. Warm tape saturation + HPF (65 Hz) + Vintage LPF (1.95 kHz) ---
    final Float64List filtered = Float64List(n);
    const double dt = 1.0 / sampleRate;
    const double hpRc = 1.0 / (2.0 * math.pi * 65.0);
    const double hpAlpha = hpRc / (hpRc + dt);
    double hpPrevIn = 0.0;
    double hpPrevOut = 0.0;

    const double w0 = 2.0 * math.pi * 1950.0 / sampleRate;
    final double cosW0 = math.cos(w0);
    final double sinW0 = math.sin(w0);
    final double alpha = sinW0 / (2.0 * 0.68);
    final double b0 = ((1.0 - cosW0) * 0.5) / (1.0 + alpha);
    final double b1 = (1.0 - cosW0) / (1.0 + alpha);
    final double b2 = b0;
    final double a1 = (-2.0 * cosW0) / (1.0 + alpha);
    final double a2 = (1.0 - alpha) / (1.0 + alpha);
    double x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;

    final double tanhNorm = _tanh(1.18);
    for (int i = 0; i < n; i++) {
      final double driven = _tanh(input[i] * dryScale * 1.18) / tanhNorm;
      final double hp = hpAlpha * (hpPrevOut + driven - hpPrevIn);
      hpPrevIn = driven;
      hpPrevOut = hp;

      final double lp = b0 * hp + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
      x2 = x1;
      x1 = hp;
      y2 = y1;
      y1 = lp;
      filtered[i] = lp;
    }

    // --- 2. Analog Tape Wow & Flutter + Warm Dream-Pop Chorus ---
    final Float64List modulated = Float64List(n);
    const int modBufLen = 1024;
    final Float64List tapeBuf = Float64List(modBufLen);
    int modWrite = 0;

    // Gentle cassette wow (0.42 Hz) + subtle flutter (3.1 Hz)
    const double tapeBase = 0.0040 * sampleRate; // 4.0 ms
    const double wowDepth = 0.00105 * sampleRate; // ±1.05 ms
    const double flutterDepth = 0.00012 * sampleRate; // ±0.12 ms
    const double wowRate = 2.0 * math.pi * 0.42 / sampleRate;
    const double flutterRate = 2.0 * math.pi * 3.1 / sampleRate;

    // Lush slow chorus tap
    const double chorusBase = 0.0125 * sampleRate; // 12.5 ms
    const double chorusDepth = 0.0028 * sampleRate; // ±2.8 ms
    const double chorusRate = 2.0 * math.pi * 0.48 / sampleRate;

    for (int i = 0; i < n; i++) {
      tapeBuf[modWrite] = filtered[i];

      final double tapeDelay = tapeBase +
          wowDepth * math.sin(i * wowRate + 0.3) +
          flutterDepth * math.sin(i * flutterRate);
      final double tapeSig =
          _readCircularLinear(tapeBuf, modWrite - tapeDelay, modBufLen);

      final double cDelay =
          chorusBase + chorusDepth * math.sin(i * chorusRate + 1.5);
      final double cSig =
          _readCircularLinear(tapeBuf, modWrite - cDelay, modBufLen);

      modulated[i] = tapeSig * 0.78 + cSig * 0.24;
      modWrite = (modWrite + 1) % modBufLen;
    }

    // --- 3. Dark Velvety Plate/Room Reverb + Silky Post-LPF ---
    const List<int> combDelays = <int>[641, 797, 887, 953];
    const double combFeedback = 0.78;
    const double combDamp = 0.56;
    final List<Float64List> combBufs =
        combDelays.map((int len) => Float64List(len)).toList(growable: false);
    final List<int> combIdx = List<int>.filled(combDelays.length, 0);
    final Float64List combLp = Float64List(combDelays.length);

    const List<int> apDelays = <int>[107, 37];
    const double apGain = 0.5;
    final List<Float64List> apBufs =
        apDelays.map((int len) => Float64List(len)).toList(growable: false);
    final List<int> apIdx = List<int>.filled(apDelays.length, 0);

    const double postRc = 1.0 / (2.0 * math.pi * 2400.0);
    const double postAlpha = dt / (postRc + dt);
    double postLp = 0.0;

    final Float64List output = Float64List(n);
    for (int i = 0; i < n; i++) {
      final double x = modulated[i];
      double combSum = 0.0;
      for (int c = 0; c < combDelays.length; c++) {
        final Float64List buf = combBufs[c];
        final int idx = combIdx[c];
        final double y = buf[idx];
        combLp[c] = y * (1.0 - combDamp) + combLp[c] * combDamp;
        buf[idx] = x + combLp[c] * combFeedback;
        combIdx[c] = (idx + 1) % combDelays[c];
        combSum += y;
      }

      double rev = combSum * 0.25;
      for (int a = 0; a < apDelays.length; a++) {
        final Float64List buf = apBufs[a];
        final int idx = apIdx[a];
        final double delayed = buf[idx];
        final double v = rev + delayed * apGain;
        buf[idx] = v;
        rev = delayed - v * apGain;
        apIdx[a] = (idx + 1) % apDelays[a];
      }

      final double wet = x * 0.70 + rev * 0.34;
      postLp += postAlpha * (wet - postLp);
      output[i] = postLp;
    }

    return output;
  }

  /// Renders a dream-pop electric guitar chord (Men I Trust inspired):
  /// multisampled clean jazz/neck-pickup electric guitar mixed with a subtle
  /// strum and processed through warm vintage filtering, 4-stage phaser,
  /// lush chorus + subtle flanger, and a dark velvety reverb.
  static Float64List _synthesizeElectricGuitar(
    List<int> notes,
    Map<int, Float64List> sampleBank, {
    bool arpeggio = false,
    int bpm = 90,
    double? minDurationSec,
    bool lowMemoryMode = false,
  }) {
    final double stepSec =
        arpeggio ? arpeggioStepSecForBpm(bpm) : 0.028;
    final double baseDur = arpeggio
        ? math.max(2.40, (notes.length - 1) * stepSec + 1.55)
        : 2.40;
    final double durationSec =
        minDurationSec != null ? math.max(baseDur, minDurationSec) : baseDur;
    final int totalSamples = (sampleRate * durationSec).round();
    const int tailFadeSamples = 2205; // ~100 ms smooth fade-out

    final Float64List dryMix = sampleBank.isNotEmpty
        ? _mixSampledGuitar(
            notes,
            sampleBank,
            totalSamples,
            arpeggio: arpeggio,
            bpm: bpm,
          )
        : _mixFallbackElectricGuitar(
            notes,
            totalSamples,
            arpeggio: arpeggio,
            bpm: bpm,
          );

    final Float64List wetMix =
        lowMemoryMode ? dryMix : _applyDreamPopGuitarFx(dryMix);
    _normalizeAndFadeTail(wetMix, tailFadeSamples);
    return wetMix;
  }

  static Float64List _mixSampledGuitar(
    List<int> notes,
    Map<int, Float64List> sampleBank,
    int totalSamples, {
    bool arpeggio = false,
    int bpm = 90,
  }) {
    final Float64List mix = Float64List(totalSamples);
    final double strumStepSec =
        arpeggio ? arpeggioStepSecForBpm(bpm) : 0.028;
    const int attackSamples = 110; // ~5 ms soft bloom attack
    final int lastIdx = math.max(1, notes.length - 1);
    final Iterable<int> availableMidi = sampleBank.keys;

    for (int nIdx = 0; nIdx < notes.length; nIdx++) {
      final int targetMidi = notes[nIdx];
      final int baseMidi =
          GuitarSampleBank.nearestBaseMidi(targetMidi, availableMidi);
      final Float64List src = sampleBank[baseMidi]!;
      final int srcLen = src.length;
      if (srcLen < 2) {
        continue;
      }

      final double pitchRatio =
          math.pow(2.0, (targetMidi - baseMidi) / 12.0).toDouble();
      final int startSample = (nIdx * strumStepSec * sampleRate).round();
      // Gently tame highest strings in block chords; keep arpeggio steps even.
      final double stringGain =
          arpeggio ? 1.0 : 1.0 - 0.12 * (nIdx / lastIdx);

      double srcPos = 0.0;
      for (int i = startSample; i < totalSamples; i++) {
        final int idx0 = srcPos.floor();
        if (idx0 + 1 >= srcLen) {
          break;
        }
        final double frac = srcPos - idx0;
        final double s = src[idx0] * (1.0 - frac) + src[idx0 + 1] * frac;

        final int dt = i - startSample;
        final double env = dt < attackSamples ? dt / attackSamples : 1.0;

        mix[i] += s * env * stringGain;
        srcPos += pitchRatio;
      }
    }

    return mix;
  }

  /// Warm clean-electric fallback used only in headless tests where asset
  /// bundles are not loaded; still runs through the exact same DSP FX chain.
  static Float64List _mixFallbackElectricGuitar(
    List<int> notes,
    int totalSamples, {
    bool arpeggio = false,
    int bpm = 90,
  }) {
    final Float64List mix = Float64List(totalSamples);
    const int harmonicCount = 8;
    const double pluckPos = 0.23;
    final double strumStepSec =
        arpeggio ? arpeggioStepSecForBpm(bpm) : 0.011;
    const int attackSamples = 88;
    final int lastIdx = math.max(1, notes.length - 1);

    final List<double> harmonicAmps = List<double>.generate(
      harmonicCount,
      (int h) {
        final int n = h + 1;
        if (n == 1) {
          return 1.0;
        }
        final double pluckWeight = math.sin(math.pi * n * pluckPos).abs();
        return (0.35 + 0.65 * pluckWeight) / math.pow(n, 1.35);
      },
      growable: false,
    );

    for (int nIdx = 0; nIdx < notes.length; nIdx++) {
      final int midi = notes[nIdx];
      final double freq = midiToFrequency(midi);
      final int startSample = (nIdx * strumStepSec * sampleRate).round();
      final double baseDecay = 1.35 + (midi - 40).clamp(0, 48) * 0.022;
      final double stringGain = 0.86 + 0.14 * (nIdx / lastIdx);

      for (int i = startSample; i < totalSamples; i++) {
        final int dt = i - startSample;
        final double t = dt / sampleRate;
        final double attack = dt < attackSamples
            ? 0.5 * (1.0 - math.cos(math.pi * dt / attackSamples))
            : 1.0;

        double sample = 0.0;
        for (int h = 0; h < harmonicCount; h++) {
          final double hFreq = freq * (h + 1);
          if (hFreq >= sampleRate * 0.45) {
            break;
          }
          final double hDecay = baseDecay + math.pow(h, 1.35) * 1.4;
          sample += harmonicAmps[h] *
              math.exp(-t * hDecay) *
              math.sin(2.0 * math.pi * hFreq * t);
        }
        mix[i] += sample * attack * stringGain;
      }
    }

    return mix;
  }

  /// Dream-pop / Men I Trust pedalboard chain:
  /// 1. Gentle warm preamp saturation & pre-leveling
  /// 2. Vintage tone shaping (85 Hz HPF + 3.2 kHz warm 2-pole LPF)
  /// 3. 4-stage analog phaser (slow liquid sweep)
  /// 4. Lush chorus + subtle silky flanger (dual modulated delay lines)
  /// 5. Dark velvety Schroeder plate/room reverb (4 damped combs + 2 all-pass)
  static Float64List _applyDreamPopGuitarFx(Float64List input) {
    final int n = input.length;
    if (n == 0) {
      return input;
    }

    // Pre-normalize dry chord before saturation so overdrive stays consistent.
    double dryPeak = 0.0;
    for (int i = 0; i < n; i++) {
      final double a = input[i].abs();
      if (a > dryPeak) {
        dryPeak = a;
      }
    }
    final double dryScale = dryPeak > 1e-6 ? 0.85 / dryPeak : 1.0;

    // --- 1 & 2. Warm preamp saturation + HPF (85 Hz) + Vintage LPF (3.2 kHz) ---
    final Float64List filtered = Float64List(n);
    // 1-pole HPF @ ~85 Hz
    const double hpRc = 1.0 / (2.0 * math.pi * 85.0);
    const double dt = 1.0 / sampleRate;
    const double hpAlpha = hpRc / (hpRc + dt);
    double hpPrevIn = 0.0;
    double hpPrevOut = 0.0;

    // 2-pole Biquad LPF @ 1750 Hz, Q = 0.65 (warm rolled-back tone knob)
    const double w0 = 2.0 * math.pi * 1750.0 / sampleRate;
    final double cosW0 = math.cos(w0);
    final double sinW0 = math.sin(w0);
    final double alpha = sinW0 / (2.0 * 0.65);
    final double b0 = ((1.0 - cosW0) * 0.5) / (1.0 + alpha);
    final double b1 = (1.0 - cosW0) / (1.0 + alpha);
    final double b2 = b0;
    final double a1 = (-2.0 * cosW0) / (1.0 + alpha);
    final double a2 = (1.0 - alpha) / (1.0 + alpha);
    double x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;

    final double tanhNorm = _tanh(1.15);
    for (int i = 0; i < n; i++) {
      final double driven = _tanh(input[i] * dryScale * 1.15) / tanhNorm;
      final double hp = hpAlpha * (hpPrevOut + driven - hpPrevIn);
      hpPrevIn = driven;
      hpPrevOut = hp;

      final double lp = b0 * hp + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
      x2 = x1;
      x1 = hp;
      y2 = y1;
      y1 = lp;
      filtered[i] = lp;
    }

    // --- 3. 4-Stage Analog Phaser (0.34 Hz LFO, warm 240–920 Hz sweep) ---
    final Float64List phased = Float64List(n);
    final Float64List apZ = Float64List(4);
    double phaserFeedback = 0.0;
    const double phaserRate = 2.0 * math.pi * 0.34 / sampleRate;

    for (int i = 0; i < n; i++) {
      final double lfo = 0.5 * (1.0 + math.sin(i * phaserRate + 0.4));
      final double sweepHz = 240.0 + lfo * 680.0;
      final double t = math.tan(math.pi * sweepHz / sampleRate);
      final double coeff = (t - 1.0) / (t + 1.0);

      double sig = filtered[i] + phaserFeedback * 0.24;
      for (int s = 0; s < 4; s++) {
        final double y = coeff * sig + apZ[s];
        apZ[s] = sig - coeff * y;
        sig = y;
      }
      phaserFeedback = sig;
      phased[i] = filtered[i] * 0.78 + sig * 0.24;
    }

    // --- 4. Lush Chorus + Subtle Flanger (Dual Modulated Delay Lines) ---
    final Float64List modulated = Float64List(n);
    const int modBufLen = 1024; // ~46 ms max delay
    final Float64List chorusBuf = Float64List(modBufLen);
    final Float64List flangerBuf = Float64List(modBufLen);
    int modWrite = 0;

    const double chorusBase = 0.014 * sampleRate; // 14 ms
    const double chorusDepth = 0.0036 * sampleRate; // ±3.6 ms
    const double chorusRate = 2.0 * math.pi * 0.52 / sampleRate;

    const double flangerBase = 0.0055 * sampleRate; // 5.5 ms
    const double flangerDepth = 0.0016 * sampleRate; // ±1.6 ms
    const double flangerRate = 2.0 * math.pi * 0.26 / sampleRate;

    for (int i = 0; i < n; i++) {
      final double x = phased[i];
      chorusBuf[modWrite] = x;

      // Interpolated Chorus tap
      final double cDelay = chorusBase + chorusDepth * math.sin(i * chorusRate);
      final double cReadPos = modWrite - cDelay;
      final double cSample = _readCircularLinear(chorusBuf, cReadPos, modBufLen);

      // Interpolated Flanger tap with subtle feedback
      final double fDelay =
          flangerBase + flangerDepth * math.sin(i * flangerRate + 1.2);
      final double fReadPos = modWrite - fDelay;
      final double fSample =
          _readCircularLinear(flangerBuf, fReadPos, modBufLen);
      flangerBuf[modWrite] = x + fSample * 0.14;

      modulated[i] = x * 0.68 + cSample * 0.26 + fSample * 0.12;
      modWrite = (modWrite + 1) % modBufLen;
    }

    // --- 5. Dark Dreamy Plate/Room Reverb (4 damped combs + 2 all-pass) ---
    const List<int> combDelays = <int>[655, 818, 907, 964]; // ~30–44 ms
    const double combFeedback = 0.80;
    const double combDamp = 0.58; // Extra-dark velvety reverb tail
    final List<Float64List> combBufs =
        combDelays.map((int len) => Float64List(len)).toList(growable: false);
    final List<int> combIdx = List<int>.filled(combDelays.length, 0);
    final Float64List combLp = Float64List(combDelays.length);

    const List<int> apDelays = <int>[111, 37]; // ~5.0 ms, 1.7 ms
    const double apGain = 0.5;
    final List<Float64List> apBufs =
        apDelays.map((int len) => Float64List(len)).toList(growable: false);
    final List<int> apIdx = List<int>.filled(apDelays.length, 0);

    // Gentle 1-pole post-FX tone warmer (~2.2 kHz) to keep highs silky.
    const double postRc = 1.0 / (2.0 * math.pi * 2200.0);
    const double postAlpha = dt / (postRc + dt);
    double postLp = 0.0;

    final Float64List output = Float64List(n);
    for (int i = 0; i < n; i++) {
      final double x = modulated[i];
      double combSum = 0.0;
      for (int c = 0; c < combDelays.length; c++) {
        final Float64List buf = combBufs[c];
        final int idx = combIdx[c];
        final double y = buf[idx];
        combLp[c] = y * (1.0 - combDamp) + combLp[c] * combDamp;
        buf[idx] = x + combLp[c] * combFeedback;
        combIdx[c] = (idx + 1) % combDelays[c];
        combSum += y;
      }

      double rev = combSum * 0.25;
      for (int a = 0; a < apDelays.length; a++) {
        final Float64List buf = apBufs[a];
        final int idx = apIdx[a];
        final double delayed = buf[idx];
        final double v = rev + delayed * apGain;
        buf[idx] = v;
        rev = delayed - v * apGain;
        apIdx[a] = (idx + 1) % apDelays[a];
      }

      final double wet = x * 0.70 + rev * 0.36;
      postLp += postAlpha * (wet - postLp);
      output[i] = postLp;
    }

    return output;
  }

  static double _readCircularLinear(Float64List buf, double pos, int len) {
    double wrapped = pos % len;
    if (wrapped < 0) {
      wrapped += len;
    }
    final int i0 = wrapped.floor();
    final int i1 = (i0 + 1) % len;
    final double frac = wrapped - i0;
    return buf[i0] * (1.0 - frac) + buf[i1] * frac;
  }

  static double _tanh(double x) {
    final double e2x = math.exp(2.0 * x.clamp(-10.0, 10.0));
    return (e2x - 1.0) / (e2x + 1.0);
  }

  static void _normalizeAndFadeTail(Float64List samples, int tailFadeSamples) {
    if (samples.isEmpty) {
      return;
    }

    double peak = 0.0;
    for (int i = 0; i < samples.length; i++) {
      final double absVal = samples[i].abs();
      if (absVal > peak) {
        peak = absVal;
      }
    }

    final double scale = peak > 0.0 ? 0.88 / peak : 1.0;
    final int fadeStart = math.max(0, samples.length - tailFadeSamples);

    for (int i = 0; i < samples.length; i++) {
      double v = samples[i] * scale;
      if (i >= fadeStart && tailFadeSamples > 0) {
        final double fade = (samples.length - i) / tailFadeSamples;
        v *= fade;
      }
      samples[i] = v.clamp(-1.0, 1.0);
    }
  }

  /// Mixes [drums] cleanly underneath [mix] without distorting the chords or
  /// letting drum transients pull down the chord volume. Samples within
  /// `[-0.86, 0.86]` stay 100% linear; only peaks above `0.86` are softly
  /// limited.
  static void _mixDrumsCleanly(
    Float64List mix,
    Float64List drums,
    double drumVolume, {
    required int tailFadeSamples,
  }) {
    final double clampedVol = drumVolume.clamp(0.0, 1.0);
    final int len = math.min(mix.length, drums.length);
    final int fadeStart = math.max(0, mix.length - tailFadeSamples);
    const double threshold = 0.86;
    const double headroom = 1.0 - threshold;

    for (int i = 0; i < len; i++) {
      double sample = mix[i] * 0.86 + drums[i] * clampedVol * 0.72;
      final double absSample = sample.abs();
      if (absSample > threshold) {
        final double excess = absSample - threshold;
        final double limited = threshold + headroom * _tanh(excess / headroom);
        sample = sample < 0.0 ? -limited : limited;
      }
      if (i >= fadeStart && tailFadeSamples > 0) {
        sample *= (mix.length - i) / tailFadeSamples;
      }
      mix[i] = sample.clamp(-1.0, 1.0);
    }
  }

  /// Encodes normalized [-1.0, 1.0] mono float samples into a 16-bit PCM WAV.
  static Uint8List encodeWavPcm16(Float64List samples, int rate) {
    final int dataBytes = samples.length * 2;
    final ByteData buffer = ByteData(44 + dataBytes);

    // RIFF header
    buffer.setUint8(0, 0x52); // 'R'
    buffer.setUint8(1, 0x49); // 'I'
    buffer.setUint8(2, 0x46); // 'F'
    buffer.setUint8(3, 0x46); // 'F'
    buffer.setUint32(4, 36 + dataBytes, Endian.little);
    buffer.setUint8(8, 0x57); // 'W'
    buffer.setUint8(9, 0x41); // 'A'
    buffer.setUint8(10, 0x56); // 'V'
    buffer.setUint8(11, 0x45); // 'E'

    // fmt subchunk
    buffer.setUint8(12, 0x66); // 'f'
    buffer.setUint8(13, 0x6D); // 'm'
    buffer.setUint8(14, 0x74); // 't'
    buffer.setUint8(15, 0x20); // ' '
    buffer.setUint32(16, 16, Endian.little); // PCM subchunk size
    buffer.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
    buffer.setUint16(22, 1, Endian.little); // NumChannels = 1 (Mono)
    buffer.setUint32(24, rate, Endian.little); // SampleRate
    buffer.setUint32(28, rate * 2, Endian.little); // ByteRate
    buffer.setUint16(32, 2, Endian.little); // BlockAlign
    buffer.setUint16(34, 16, Endian.little); // BitsPerSample

    // data subchunk
    buffer.setUint8(36, 0x64); // 'd'
    buffer.setUint8(37, 0x61); // 'a'
    buffer.setUint8(38, 0x74); // 't'
    buffer.setUint8(39, 0x61); // 'a'
    buffer.setUint32(40, dataBytes, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      final int pcm = (samples[i].clamp(-1.0, 1.0) * 32767.0).round();
      buffer.setInt16(44 + i * 2, pcm, Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}
