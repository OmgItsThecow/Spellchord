import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harmonic_explorer/core/audio/cowdrums_engine.dart';
import 'package:harmonic_explorer/core/audio/midi_exporter.dart';
import 'package:harmonic_explorer/core/engine/guitar_voicing_solver.dart';
import 'package:harmonic_explorer/core/localization/app_strings.dart';
import 'package:harmonic_explorer/core/models/chord_spec.dart';
import 'package:harmonic_explorer/core/storage/app_settings_storage.dart';
import 'package:harmonic_explorer/core/storage/preset_storage.dart';
import 'package:harmonic_explorer/state/explorer_controller.dart';
import 'package:harmonic_explorer/ui/screens/explorer_workspace.dart';
import 'package:harmonic_explorer/ui/theme/dark_theme.dart';
import 'package:harmonic_explorer/ui/visualizers/guitar_fretboard_painter.dart';
import 'package:harmonic_explorer/ui/widgets/explained_control.dart';
import 'package:harmonic_explorer/ui/widgets/progression_fullscreen_sheet.dart';

void main() {
  group('AppSettingsStorage & Legacy Preset Fallback', () {
    test('round-trips AppSettings and falls back to legacy harmonic_explorer presets',
        () async {
      final Directory tempDir =
          await Directory.systemTemp.createTemp('cowchord_storage_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final File settingsFile = File('${tempDir.path}/settings.json');
      final AppSettings original = AppSettings(
        languageCode: 'es',
        visualizerMode: 'guitar',
        guitarTuningMidi: GuitarTuningPreset.dropD.openStringMidi,
        guitarStringMask: GuitarStringMaskPreset.topFour.mask,
        leftHandedFretboard: true,
        bpm: 118,
        loopPlayback: true,
        drumsEnabled: true,
        cowdrumsGrooveId: 'indiepop_bedroom',
        drumVolume: 0.65,
        soundEnabled: true,
        showRomanNumerals: false,
        showScaleOverlay: true,
        showTheoryInspector: true,
        activeImprovScaleIndex: 1,
        lastProgression: <ChordSpec>[
          ChordSpec.major7(0, id: 'c1').copyWith(beats: 2, guitarVoicingIndex: 1),
          ChordSpec.minor7(9, id: 'c2').copyWith(beats: 8),
        ],
        lastActivePresetName: 'My Sketch',
      );

      await AppSettingsStorage.save(original, fileOverride: settingsFile);
      final AppSettings? loaded =
          await AppSettingsStorage.load(fileOverride: settingsFile);

      expect(loaded, isNotNull);
      expect(loaded!.languageCode, 'es');
      expect(loaded.visualizerMode, 'guitar');
      expect(loaded.leftHandedFretboard, isTrue);
      expect(loaded.bpm, 118);
      expect(loaded.showScaleOverlay, isTrue);
      expect(loaded.showTheoryInspector, isTrue);
      expect(loaded.lastProgression!.length, 2);
      expect(loaded.lastProgression![0].beats, 2);
      expect(loaded.lastProgression![0].guitarVoicingIndex, 1);
      expect(loaded.lastProgression![1].beats, 8);

      // Legacy fallback: primary file absent, legacy file present
      final File primaryPresets = File('${tempDir.path}/cowchord_presets.json');
      final File legacyPresets = File('${tempDir.path}/legacy_presets.json');
      await PresetStorage.saveUserPresets(
        <String, List<ChordSpec>>{
          'Legacy Groove': <ChordSpec>[ChordSpec.major(2, id: 'leg_1')],
        },
        fileOverride: legacyPresets,
      );

      final Map<String, List<ChordSpec>> restored =
          await PresetStorage.loadUserPresets(
        fileOverride: primaryPresets,
        legacyFileOverride: legacyPresets,
      );
      expect(restored.containsKey('Legacy Groove'), isTrue);
      expect(restored['Legacy Groove']!.first.rootPc, 2);
    });
  });

  group('Chord Timing, Guitar Candidates & MidiExporter', () {
    test('MidiExporter writes requested BPM and variable per-chord beats', () {
      final Uint8List midi120 = MidiExporter.encodeMidiBytes(
        chordMidiNotes: const <List<int>>[
          <int>[60, 64, 67],
          <int>[62, 65, 69],
        ],
        bpm: 120,
        chordBeats: const <int>[2, 8],
      );

      // Verify MThd header
      expect(String.fromCharCodes(midi120.sublist(0, 4)), 'MThd');

      // Verify tempo meta-event for 120 BPM = 500,000 us = 0x07 A1 20
      bool foundTempo120 = false;
      for (int i = 0; i < midi120.length - 5; i++) {
        if (midi120[i] == 0xFF &&
            midi120[i + 1] == 0x51 &&
            midi120[i + 2] == 0x03) {
          final int us =
              (midi120[i + 3] << 16) | (midi120[i + 4] << 8) | midi120[i + 5];
          expect(us, 500000);
          foundTempo120 = true;
          break;
        }
      }
      expect(foundTempo120, isTrue);

      // Variable beats (2 + 8) produce different delta encodings than uniform 4 + 4
      final Uint8List midiUniform = MidiExporter.encodeMidiBytes(
        chordMidiNotes: const <List<int>>[
          <int>[60, 64, 67],
          <int>[62, 65, 69],
        ],
        bpm: 120,
        chordBeats: const <int>[4, 4],
      );
      expect(midi120, isNot(equals(midiUniform)));
    });

    test('GuitarVoicingSolver returns multiple distinct playable neck shapes', () {
      final ChordSpec chord = ChordSpec.major7(7, id: 'gmaj7');
      final List<GuitarVoicing> candidates =
          GuitarVoicingSolver.solveChordCandidates(
        chord: chord,
        openStringMidi: GuitarTuningPreset.standard.openStringMidi,
        stringMask: GuitarStringMaskPreset.allSix.mask,
      );

      expect(candidates.length, greaterThan(1));
      final Set<String> fingerprints = candidates
          .map(
            (GuitarVoicing v) => v.stringNotes
                .map((GuitarFretNote n) => n.fret?.toString() ?? 'x')
                .join('-'),
          )
          .toSet();
      expect(fingerprints.length, candidates.length);
      for (final GuitarVoicing v in candidates) {
        if (v.maxFret > 0 && v.minFret > 0) {
          expect(v.maxFret - v.minFret, lessThanOrEqualTo(4));
        }
      }
    });

    test('switching CowDrums groove preserves user BPM unless matchGrooveBpm is called', () {
      final ExplorerController controller = ExplorerController(
        loadPersistedPresets: false,
        loadPersistedSettings: false,
        enableAudio: false,
        initialLanguage: AppLanguage.en,
      );
      addTearDown(controller.dispose);

      controller.setBpm(132);
      final CowdrumsGroove nextGroove = CowdrumsEngine.availableGrooves.last;
      controller.setCowdrumsGroove(nextGroove);

      expect(controller.cowdrumsGroove.id, nextGroove.id);
      expect(controller.bpm, 132);

      controller.matchGrooveBpm();
      expect(controller.bpm, nextGroove.recommendedBpm.clamp(50, 160));
    });

    test('stepGuitarVoicing cycles alternate guitar shapes and supports undo', () {
      final ExplorerController controller = ExplorerController(
        loadPersistedPresets: false,
        loadPersistedSettings: false,
        enableAudio: false,
        initialLanguage: AppLanguage.en,
      );
      addTearDown(controller.dispose);

      controller.setVisualizerMode(VisualizerMode.guitar);
      expect(controller.candidateGuitarVoicingsForSelected.length, greaterThan(1));
      final int initialPos = controller.selectedGuitarVoicingPositionIndex;
      controller.stepGuitarVoicing(0, 1);
      expect(
        controller.selectedGuitarVoicingPositionIndex,
        isNot(equals(initialPos)),
      );
      expect(controller.undo(), isTrue);
      expect(controller.selectedGuitarVoicingPositionIndex, initialPos);
    });
  });

  group('Workspace Alignment & Regression Widgets', () {
    testWidgets('tapping chord beat badge cycles 4 -> 2 -> 1 -> 8 -> 4',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ExplorerController controller = ExplorerController(
        loadPersistedPresets: false,
        loadPersistedSettings: false,
        enableAudio: false,
        initialLanguage: AppLanguage.en,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: AppDarkTheme.themeData,
          home: ExplorerWorkspace(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final Finder beatsBadge = find.byKey(const ValueKey<String>('chord_beats_0'));
      expect(beatsBadge, findsOneWidget);
      expect(controller.beatsForChord(0), 4);

      await tester.tap(beatsBadge);
      await tester.pumpAndSettle();
      expect(controller.beatsForChord(0), 2);

      await tester.tap(beatsBadge);
      await tester.pumpAndSettle();
      expect(controller.beatsForChord(0), 1);

      await tester.tap(beatsBadge);
      await tester.pumpAndSettle();
      expect(controller.beatsForChord(0), 8);

      await tester.tap(beatsBadge);
      await tester.pumpAndSettle();
      expect(controller.beatsForChord(0), 4);
    });

    testWidgets(
      'ProgressionFullscreenView renders Close button, Play button, instrument toggle, and leftHanded fretboard',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ExplorerController controller = ExplorerController(
          loadPersistedPresets: false,
          loadPersistedSettings: false,
          enableAudio: false,
          initialLanguage: AppLanguage.en,
        );
        addTearDown(controller.dispose);
        controller.setVisualizerMode(VisualizerMode.guitar);
        controller.toggleLeftHandedFretboard();
        controller.toggleScaleOverlay();

        await tester.pumpWidget(
          MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: AppDarkTheme.themeData,
            home: Builder(
              builder: (BuildContext context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showProgressionFullscreenDialog(
                    context: context,
                    controller: controller,
                  ),
                  child: const Text('Open Stage'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Stage'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('fullscreen_close_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('fullscreen_play_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('fullscreen_instrument_toggle')),
          findsOneWidget,
        );

        // Verify GuitarFretboardPainter receives leftHanded: true and scale overlay
        final Iterable<CustomPaint> paints =
            tester.widgetList<CustomPaint>(find.byType(CustomPaint));
        final List<GuitarFretboardPainter> guitarPainters = paints
            .map((CustomPaint p) => p.painter)
            .whereType<GuitarFretboardPainter>()
            .toList();
        expect(guitarPainters, isNotEmpty);
        expect(guitarPainters.first.leftHanded, isTrue);
        expect(guitarPainters.first.scaleOverlayPcs, isNotEmpty);

        // Close button cleanly pops the fullscreen route
        await tester
            .tap(find.byKey(const ValueKey<String>('fullscreen_close_button')));
        await tester.pumpAndSettle();
        expect(find.text('Open Stage'), findsOneWidget);
      },
    );

    testWidgets(
      'hovering ExplainedControl triggers zero ExplorerController notifications',
      (WidgetTester tester) async {
        final ExplorerController controller = ExplorerController(
          loadPersistedPresets: false,
          loadPersistedSettings: false,
          enableAudio: false,
          initialLanguage: AppLanguage.en,
        );
        addTearDown(controller.dispose);

        int notifications = 0;
        controller.addListener(() => notifications++);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ExplainedControl(
                  controller: controller,
                  explanation: 'Sample tooltip',
                  child: const SizedBox(
                    width: 80,
                    height: 40,
                    child: Text('Hover Me'),
                  ),
                ),
              ),
            ),
          ),
        );

        final TestGesture gesture =
            await tester.createGesture(kind: PointerDeviceKind.mouse);
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        await tester.pump();

        await gesture.moveTo(tester.getCenter(find.text('Hover Me')));
        await tester.pump(const Duration(milliseconds: 400));

        expect(notifications, 0);
      },
    );
  });
}
