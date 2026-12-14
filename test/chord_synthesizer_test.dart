import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:harmonic_explorer/core/audio/chord_synthesizer.dart';
import 'package:harmonic_explorer/core/audio/cowdrums_engine.dart';
import 'package:harmonic_explorer/core/audio/guitar_sample_bank.dart';
import 'package:harmonic_explorer/core/audio/midi_exporter.dart';
import 'package:harmonic_explorer/services/cowdrums_detector.dart';
import 'package:harmonic_explorer/state/explorer_controller.dart';

void main() {
  group('ChordSynthesizer', () {
    test('converts MIDI 69 to 440 Hz', () {
      expect(ChordSynthesizer.midiToFrequency(69), closeTo(440.0, 1e-6));
      expect(ChordSynthesizer.midiToFrequency(57), closeTo(220.0, 1e-6));
    });

    test('synthesizes valid RIFF WAV bytes for piano and guitar chords', () {
      final List<int> cMaj7 = <int>[48, 52, 55, 59];

      for (final SynthInstrument instrument in SynthInstrument.values) {
        final Uint8List wav = ChordSynthesizer.synthesizeChordWav(
          midiNotes: cMaj7,
          instrument: instrument,
        );

        expect(wav.length, greaterThan(44));
        // 'RIFF'
        expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
        // 'WAVE'
        expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
        // 'fmt '
        expect(String.fromCharCodes(wav.sublist(12, 16)), 'fmt ');
        // 'data'
        expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');

        // Verify non-zero audio energy in PCM samples
        final ByteData data = ByteData.sublistView(wav, 44);
        int maxAbs = 0;
        for (int offset = 0; offset + 1 < data.lengthInBytes; offset += 2) {
          final int sample = data.getInt16(offset, Endian.little).abs();
          if (sample > maxAbs) {
            maxAbs = sample;
          }
        }
        expect(maxAbs, greaterThan(1000));
      }
    });

    test('handles empty note list gracefully', () {
      final Uint8List wav = ChordSynthesizer.synthesizeChordWav(
        midiNotes: const <int>[],
        instrument: SynthInstrument.piano,
      );
      expect(wav.length, 44);
    });

    test('guitar synthesis sustains clear chord tone without noise dominance', () {
      final Uint8List wav = ChordSynthesizer.synthesizeChordWav(
        midiNotes: const <int>[40, 47, 52, 56, 59, 64],
        instrument: SynthInstrument.guitar,
      );
      final ByteData data = ByteData.sublistView(wav, 44);
      const int rate = ChordSynthesizer.sampleRate;
      final int sustainStart = (0.15 * rate).round();
      final int sustainEnd = (0.60 * rate).round();

      double sumSq = 0.0;
      int count = 0;
      for (int i = sustainStart; i < sustainEnd; i++) {
        final double sample = data.getInt16(i * 2, Endian.little) / 32767.0;
        sumSq += sample * sample;
        count++;
      }
      final double sustainRms = sumSq > 0 ? (sumSq / count) : 0.0;
      // Sustain region should carry substantial musical energy (RMS > 0.12).
      expect(sustainRms, greaterThan(0.12 * 0.12));
    });

    test('decodes all bundled electric guitar multisamples and renders dream-pop chord', () {
      final Map<int, Float64List> bank = <int, Float64List>{};
      for (final MapEntry<int, String> entry
          in GuitarSampleBank.sampleAssets.entries) {
        final File file = File(entry.value);
        expect(file.existsSync(), isTrue, reason: 'Missing ${entry.value}');
        final Float64List decoded =
            GuitarSampleBank.decodeWavPcm16(file.readAsBytesSync());
        expect(decoded.length, greaterThan(10000));
        bank[entry.key] = decoded;
      }

      expect(GuitarSampleBank.nearestBaseMidi(42, bank.keys), 40);
      expect(GuitarSampleBank.nearestBaseMidi(58, bank.keys), 56);
      expect(GuitarSampleBank.nearestBaseMidi(65, bank.keys), 64);

      final Uint8List wav = ChordSynthesizer.synthesizeChordWav(
        midiNotes: const <int>[48, 55, 59, 64, 67],
        instrument: SynthInstrument.guitar,
        guitarSamples: bank,
      );
      expect(wav.length, greaterThan(44 + 40000 * 2));
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    });

    test('MidiExporter encodes valid SMF Type 0 MIDI bytes and writes temp .mid file', () {
      final Uint8List midi = MidiExporter.encodeMidiBytes(
        chordMidiNotes: const <List<int>>[
          <int>[50, 57, 61, 66], // Dmaj7
          <int>[43, 50, 54, 59], // Gmaj7
        ],
        trackName: 'Dream Pop',
      );

      // Verify SMF header 'MThd' and track chunk 'MTrk'
      expect(String.fromCharCodes(midi.sublist(0, 4)), 'MThd');
      expect(String.fromCharCodes(midi.sublist(14, 18)), 'MTrk');
      // Verify End-of-Track meta-event FF 2F 00 at tail
      expect(midi.sublist(midi.length - 3), const <int>[0xFF, 0x2F, 0x00]);
      // Verify Note On (0x90) and Note Off (0x80) events exist
      expect(midi, contains(0x90));
      expect(midi, contains(0x80));

      final File tempFile = MidiExporter.writeTempMidiFile(
        chordMidiNotes: const <List<int>>[
          <int>[50, 57, 61, 66],
        ],
        suggestedName: 'Spellchord_Dmaj7/A',
      );
      expect(tempFile.existsSync(), isTrue);
      expect(tempFile.path.endsWith('.mid'), isTrue);
      expect(tempFile.lengthSync(), greaterThan(30));
    });

    test('synthesizeProgressionWav renders sample-accurate loop and tail buffers', () {
      const List<List<int>> chords = <List<int>>[
        <int>[48, 52, 55, 59], // Cmaj7 (4 beats)
        <int>[45, 52, 55, 60], // Am7   (4 beats)
        <int>[50, 53, 57, 60], // Dm7   (2 beats)
        <int>[43, 50, 53, 59], // G7    (2 beats)
      ];
      const List<int> beats = <int>[4, 4, 2, 2]; // 12 total beats

      final Uint8List loopWav120 = ChordSynthesizer.synthesizeProgressionWav(
        chordMidiNotes: chords,
        chordBeats: beats,
        instrument: SynthInstrument.piano,
        arpeggio: true,
        arpeggioPattern: ArpeggioPattern.upDown,
        bpm: 120,
        loop: true,
      );
      // 12 beats at 120 BPM = 6.0 seconds exact
      final int expectedLoopBytes120 =
          44 + (6.0 * ChordSynthesizer.sampleRate).round() * 2;
      expect(String.fromCharCodes(loopWav120.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(loopWav120.sublist(8, 12)), 'WAVE');
      expect(loopWav120.length, expectedLoopBytes120);

      final Uint8List tailWav120 = ChordSynthesizer.synthesizeProgressionWav(
        chordMidiNotes: chords,
        chordBeats: beats,
        instrument: SynthInstrument.piano,
        arpeggio: true,
        arpeggioPattern: ArpeggioPattern.upDown,
        bpm: 120,
        loop: false,
      );
      final int expectedTailBytes120 = expectedLoopBytes120 +
          (1.15 * ChordSynthesizer.sampleRate).round() * 2;
      expect(tailWav120.length, expectedTailBytes120);

      final Uint8List loopWav60 = ChordSynthesizer.synthesizeProgressionWav(
        chordMidiNotes: chords,
        chordBeats: beats,
        instrument: SynthInstrument.guitar,
        bpm: 60,
        drumGroove: CowdrumsEngine.grooves.first,
        drumKit: CowdrumsKit.room,
        drumVolume: 0.72,
        loop: true,
      );
      // 12 beats at 60 BPM = 12.0 seconds exact (2x length of 120 BPM)
      final int expectedLoopBytes60 =
          44 + (12.0 * ChordSynthesizer.sampleRate).round() * 2;
      expect(loopWav60.length, expectedLoopBytes60);
    });
  });

  group('ExplorerController Audio Controls', () {
    test('toggles sound and triggers playback safely in headless tests', () {
      final ExplorerController controller = ExplorerController(
        loadPersistedPresets: false,
        enableAudio: false,
      );
      addTearDown(controller.dispose);

      expect(controller.soundEnabled, isTrue);
      controller.playSelectedChord();

      controller.setVisualizerMode(VisualizerMode.guitar);
      controller.playSelectedChord();

      controller.togglePlayProgression();
      expect(controller.isPlayingProgression, isTrue);
      controller.togglePlayProgression();
      expect(controller.isPlayingProgression, isFalse);

      controller.toggleSound();
      expect(controller.soundEnabled, isFalse);

      controller.toggleSound();
      expect(controller.soundEnabled, isTrue);
    });

    test('CowDrums integration unlocks when installed and mixes groove WAV', () async {
      CowdrumsDetector.debugOverrideInstalled = false;
      final ExplorerController unlinked = ExplorerController(
        loadPersistedPresets: false,
        enableAudio: false,
      );
      addTearDown(unlinked.dispose);
      await unlinked.recheckCowdrumsInstalled();
      expect(unlinked.isCowdrumsInstalled, isFalse);
      unlinked.toggleDrumsEnabled();
      expect(unlinked.drumsEnabled, isFalse);

      CowdrumsDetector.debugOverrideInstalled = true;
      addTearDown(() => CowdrumsDetector.debugOverrideInstalled = null);
      final ExplorerController linked = ExplorerController(
        loadPersistedPresets: false,
        enableAudio: false,
      );
      addTearDown(linked.dispose);
      await linked.recheckCowdrumsInstalled();
      expect(linked.isCowdrumsInstalled, isTrue);

      linked.toggleDrumsEnabled();
      expect(linked.drumsEnabled, isTrue);

      final String initialGroove = linked.cowdrumsGroove.id;
      linked.cycleCowdrumsGroove();
      expect(linked.cowdrumsGroove.id, isNot(initialGroove));
      expect(linked.bpm, linked.cowdrumsGroove.recommendedBpm);

      final Uint8List wavWithDrums = ChordSynthesizer.synthesizeChordWav(
        midiNotes: const <int>[48, 52, 55, 59],
        instrument: SynthInstrument.piano,
        arpeggio: true,
        arpeggioPattern: ArpeggioPattern.upDown,
        bpm: 100,
        beats: 4,
        drumGroove: linked.cowdrumsGroove,
        drumKit: linked.cowdrumsKit,
        drumVolume: 0.75,
      );
      expect(wavWithDrums.length, greaterThan(44));
      expect(String.fromCharCodes(wavWithDrums.sublist(0, 4)), 'RIFF');
    });
  });
}
