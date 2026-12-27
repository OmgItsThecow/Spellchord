import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/audio/chord_audio_player.dart';
import '../core/audio/chord_synthesizer.dart';
import '../core/audio/cowdrums_engine.dart';
import '../core/engine/guitar_voicing_solver.dart';
import '../core/engine/harmonic_analyzer.dart';
import '../core/engine/improvisation_scale_engine.dart';
import '../core/engine/modal_interchange.dart';
import '../core/engine/voice_leading_engine.dart';
import '../core/localization/app_strings.dart';
import '../core/models/chord_spec.dart';
import '../core/models/chord_voicing.dart';
import '../core/models/harmonic_function.dart';
import '../core/models/interval_profile.dart';
import '../core/models/midi_pitch.dart';
import '../core/models/scale_mode.dart';
import '../core/storage/app_settings_storage.dart';
import '../core/storage/preset_storage.dart';

enum VisualizerMode {
  piano,
  guitar,
}

enum PresetCategory {
  all,
  popIndie,
  jazzSoul,
  modalGroove,
  darkCinematic,
  saved,
}

/// Central reactive state controller driving harmonic analysis, MIDI voice
/// leading, modal interchange suggestions, improvisation scales, persistence,
/// and piano/guitar visualizers.
class ExplorerController extends ChangeNotifier {
  ExplorerController({
    bool loadPersistedPresets = true,
    bool? loadPersistedSettings,
    bool enableAudio = true,
    AppLanguage? initialLanguage,
    File? settingsFileOverride,
  })  : _enableAudio = enableAudio,
        _persistSettings = loadPersistedSettings ?? loadPersistedPresets,
        _settingsFileOverride = settingsFileOverride,
        _audioPlayer = enableAudio ? ChordAudioPlayer() : null,
        _language = initialLanguage ?? _detectSystemLanguage() {
    _progression = _buildPreset('Dream Pop');
    _activePresetName = 'Dream Pop';
    _cowdrumsGroove = CowdrumsEngine.availableGrooves.first;
    _cowdrumsKit = _cowdrumsGroove.recommendedKit;
    _recompute();
    if (loadPersistedPresets) {
      _initUserPresets();
    }
    if (_persistSettings) {
      _initPersistedSettings();
    }
    _initLowMemoryDetection();
  }

  static AppLanguage _detectSystemLanguage() {
    try {
      final String code =
          PlatformDispatcher.instance.locale.languageCode.toLowerCase();
      if (code == 'es') {
        return AppLanguage.es;
      }
    } catch (_) {}
    return AppLanguage.en;
  }

  static const List<String> presetNames = <String>[
    'Dream Pop',
    'Pop Anthem + Minor iv',
    'Creep / Chromatic Major',
    'Epic Minor Axis',
    'Canon / Pachelbel',
    'City Pop / Backdoor',
    'Royal Road (J-Pop)',
    '50s / Soul Turnaround',
    'Marusa (Just the Two of Us)',
    'Bossa Nova Turnaround',
    'ii-V-I + Sec Dom',
    'Jazz Blues Turnaround',
    'Gospel Walk-Up',
    'Autumn Leaves Cycle',
    'Neo-Soul Extended',
    'Diminished Passing',
    'Dorian Funk Vamp',
    'Mixolydian Classic Rock',
    'Lydian Dreamscape',
    'Modal Interchange',
    'Andalusian Cadence',
    'Phrygian Flamenco',
    'Cinematic Chromatic Mediant',
  ];

  static PresetCategory categoryForPreset(String name) {
    switch (name) {
      case 'Dream Pop':
      case 'Pop Anthem + Minor iv':
      case 'Creep / Chromatic Major':
      case 'Epic Minor Axis':
      case 'Canon / Pachelbel':
      case 'City Pop / Backdoor':
      case 'Royal Road (J-Pop)':
        return PresetCategory.popIndie;
      case '50s / Soul Turnaround':
      case 'Marusa (Just the Two of Us)':
      case 'Bossa Nova Turnaround':
      case 'ii-V-I + Sec Dom':
      case 'Jazz Blues Turnaround':
      case 'Gospel Walk-Up':
      case 'Autumn Leaves Cycle':
      case 'Neo-Soul Extended':
      case 'Diminished Passing':
        return PresetCategory.jazzSoul;
      case 'Dorian Funk Vamp':
      case 'Mixolydian Classic Rock':
      case 'Lydian Dreamscape':
      case 'Modal Interchange':
        return PresetCategory.modalGroove;
      case 'Andalusian Cadence':
      case 'Phrygian Flamenco':
      case 'Cinematic Chromatic Mediant':
        return PresetCategory.darkCinematic;
      default:
        return PresetCategory.popIndie;
    }
  }

  static String presetSubtitle(String name, {bool isEs = false}) {
    switch (name) {
      case 'Dream Pop':
        return isEs
            ? 'Nostálgico · IVΔ7 – iii7 – ii7 – IΔ7/5'
            : 'Nostalgic · IVΔ7 – iii7 – ii7 – IΔ7/5';
      case 'Pop Anthem + Minor iv':
        return isEs
            ? 'Clásico · I – V – vi – IV – iv – I'
            : 'Anthemic · I – V – vi – IV – iv – I';
      case 'Creep / Chromatic Major':
        return isEs
            ? 'Agridulce · I – III7 – IV – iv'
            : 'Bittersweet · I – III7 – IV – iv';
      case 'Epic Minor Axis':
        return isEs
            ? 'Moderno · i – bVI – bIII – bVII'
            : 'Modern · i – bVI – bIII – bVII';
      case 'Canon / Pachelbel':
        return isEs
            ? 'Bajo descendente · I – V – vi – iii – IV – I – IV – V'
            : 'Stepwise bass · I – V – vi – iii – IV – I – IV – V';
      case 'City Pop / Backdoor':
        return isEs
            ? 'Suave · IVΔ7 – iv7 – bVII9 – IΔ9'
            : 'Lush · IVΔ7 – iv7 – bVII9 – IΔ9';
      case 'Royal Road (J-Pop)':
        return isEs
            ? 'Emotivo · IVΔ7 – V7 – iii7 – vi7'
            : 'Uplifting · IVΔ7 – V7 – iii7 – vi7';
      case '50s / Soul Turnaround':
        return isEs
            ? 'Cálido · I – vi7 – ii7 – V7'
            : 'Warm · I – vi7 – ii7 – V7';
      case 'Marusa (Just the Two of Us)':
        return isEs
            ? 'Groove · IVΔ7 – iii7 – vi7 – v7 – I7'
            : 'Groove · IVΔ7 – iii7 – vi7 – v7 – I7';
      case 'Bossa Nova Turnaround':
        return isEs
            ? 'Relajado · IΔ7 – II9 – ii7 – V13 – IΔ9'
            : 'Laid-back · IΔ7 – II9 – ii7 – V13 – IΔ9';
      case 'ii-V-I + Sec Dom':
        return isEs
            ? 'Jazz · ii9 – V13 – IΔ9 – V7/ii'
            : 'Jazz · ii9 – V13 – IΔ9 – V7/ii';
      case 'Jazz Blues Turnaround':
        return isEs
            ? 'Blues · I7 – IV9 – I7 – VI7 – ii7 – V13'
            : 'Blues · I7 – IV9 – I7 – VI7 – ii7 – V13';
      case 'Gospel Walk-Up':
        return isEs
            ? 'Inversiones · I – I/3 – IV – #iv°7 – I/5'
            : 'Slash bass · I – I/3 – IV – #iv°7 – I/5';
      case 'Autumn Leaves Cycle':
        return isEs
            ? 'Círculo de quintas · ii7 – V7 – IΔ7 – IVΔ7 – viiø7'
            : 'Circle of 5ths · ii7 – V7 – IΔ7 – IVΔ7 – viiø7';
      case 'Neo-Soul Extended':
        return isEs
            ? 'Tensiones · i9 – iv9 – bVII13 – bIIIΔ9'
            : 'Extended · i9 – iv9 – bVII13 – bIIIΔ9';
      case 'Diminished Passing':
        return isEs
            ? 'Cromático · IΔ7 – #i°7 – ii7 – #ii°7 – iii7'
            : 'Chromatic · IΔ7 – #i°7 – ii7 – #ii°7 – iii7';
      case 'Dorian Funk Vamp':
        return isEs
            ? 'Dórico · i9 – IV13'
            : 'Dorian · i9 – IV13';
      case 'Mixolydian Classic Rock':
        return isEs
            ? 'Mixolidio · I – bVII – IV – I'
            : 'Mixolydian · I – bVII – IV – I';
      case 'Lydian Dreamscape':
        return isEs
            ? 'Lidio · IΔ7 – II(add9) – IΔ7 – vii7'
            : 'Lydian · IΔ7 – II(add9) – IΔ7 – vii7';
      case 'Modal Interchange':
        return isEs
            ? 'Acordes prestados · IΔ7 – bVIΔ7 – bVII7 – iv7'
            : 'Borrowed chords · IΔ7 – bVIΔ7 – bVII7 – iv7';
      case 'Andalusian Cadence':
        return isEs
            ? 'Flamenco · i – bVII – bVIΔ7 – V7'
            : 'Flamenco · i – bVII – bVIΔ7 – V7';
      case 'Phrygian Flamenco':
        return isEs
            ? 'Frigio oscuro · i – bIIΔ7 – bIII – bIIΔ7'
            : 'Dark Phrygian · i – bIIΔ7 – bIII – bIIΔ7';
      case 'Cinematic Chromatic Mediant':
        return isEs
            ? 'Cinematográfico · IΔ7 – bIIIΔ7 – bVIΔ7 – V7(b9)'
            : 'Cinematic · IΔ7 – bIIIΔ7 – bVIΔ7 – V7(b9)';
      default:
        return isEs ? 'Progresión guardada' : 'Saved progression';
    }
  }

  static const Set<int> _flatKeyTonics = <int>{1, 3, 5, 6, 8, 10};

  List<ChordSpec> _progression = <ChordSpec>[];
  int _selectedChordIndex = 0;
  int _bpm = 90;
  bool _loopPlayback = false;
  bool _arpeggioMode = false;
  ArpeggioPattern _arpeggioPattern = ArpeggioPattern.up;
  bool _leftHandedFretboard = false;
  bool _showRomanNumerals = true;
  bool _showScaleOverlay = false;
  int _activeImprovScaleIndex = 0;
  bool _showTheoryInspector = false;
  bool _drumsEnabled = false;
  late CowdrumsGroove _cowdrumsGroove;
  late CowdrumsKit _cowdrumsKit;
  double _drumVolume = 0.72;
  bool _userCustomizedDrumGroove = false;
  bool _lowMemoryMode = false;

  final Map<String, List<ChordSpec>> _userPresets = <String, List<ChordSpec>>{};
  String? _activePresetName;

  bool _isKeyLocked = false;
  int _lockedKeyTonicPc = 0;
  ScaleMode _lockedKeyMode = ScaleMode.ionian;
  KeySignatureResult _detectedKey = const KeySignatureResult(
    tonicPc: 0,
    mode: ScaleMode.ionian,
    confidenceScore: 1.0,
  );

  List<HarmonicAnalysisResult> _analyses = <HarmonicAnalysisResult>[];
  List<ChordVoicing> _pianoVoicings = <ChordVoicing>[];
  List<ChordVoicing> _candidateInversionsForSelected = <ChordVoicing>[];
  List<ChordVoicing> _allRankedForSelected = <ChordVoicing>[];
  List<BorrowedChordSuggestion> _modalSuggestionsForSelected =
      <BorrowedChordSuggestion>[];
  ScaleMode? _modalFilterMode;
  ImprovisationInsightResult? _improvInsight;

  VisualizerMode _visualizerMode = VisualizerMode.piano;
  List<int> _guitarTuningMidi =
      List<int>.from(GuitarTuningPreset.standard.openStringMidi);
  List<bool> _guitarStringMask =
      List<bool>.from(GuitarStringMaskPreset.allSix.mask);
  List<GuitarVoicing> _guitarVoicings = <GuitarVoicing>[];
  List<GuitarVoicing> _candidateGuitarVoicingsForSelected = <GuitarVoicing>[];

  final bool _enableAudio;
  final bool _persistSettings;
  final File? _settingsFileOverride;
  final ChordAudioPlayer? _audioPlayer;
  bool _soundEnabled = true;
  bool _isPlayingProgression = false;
  bool _disposed = false;
  Timer? _progressionTimer;
  Timer? _progressionRestartDebounceTimer;
  Timer? _saveSettingsDebounceTimer;

  AppLanguage _language;

  static const int _maxHistoryLength = 60;
  final List<_ProgressionSnapshot> _undoStack = <_ProgressionSnapshot>[];
  final List<_ProgressionSnapshot> _redoStack = <_ProgressionSnapshot>[];

  // --- Read-only Getters ---

  bool get soundEnabled => _soundEnabled;
  bool get isPlayingProgression => _isPlayingProgression;
  AppLanguage get language => _language;
  AppStrings get strings => AppStrings(_language);
  ImprovisationInsightResult? get improvInsight => _improvInsight;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get showScaleOverlay => _showScaleOverlay;
  int get activeImprovScaleIndex => _activeImprovScaleIndex;
  bool get showTheoryInspector => _showTheoryInspector;

  List<ImprovisationScaleRecommendation> get allImprovRecommendations {
    final ImprovisationInsightResult? insight = _improvInsight;
    if (insight == null) {
      return const <ImprovisationScaleRecommendation>[];
    }
    return <ImprovisationScaleRecommendation>[
      ...insight.progressionScales,
      insight.selectedChordScale,
    ];
  }

  ImprovisationScaleRecommendation? get activeImprovScaleRecommendation {
    final List<ImprovisationScaleRecommendation> all = allImprovRecommendations;
    if (all.isEmpty) {
      return null;
    }
    final int idx = _activeImprovScaleIndex.clamp(0, all.length - 1);
    return all[idx];
  }

  Set<int> get activeScaleOverlayPitchClasses {
    if (!_showScaleOverlay) {
      return const <int>{};
    }
    final ImprovisationScaleRecommendation? rec =
        activeImprovScaleRecommendation;
    if (rec == null) {
      return const <int>{};
    }
    return rec.pitchClasses.toSet();
  }

  int? get activeScaleOverlayRootPc {
    if (!_showScaleOverlay) {
      return null;
    }
    final ImprovisationScaleRecommendation? rec =
        activeImprovScaleRecommendation;
    if (rec == null || rec.pitchClasses.isEmpty) {
      return null;
    }
    return rec.pitchClasses.first;
  }

  // --- Persistence ---

  Future<void> _initPersistedSettings() async {
    final AppSettings? s =
        await AppSettingsStorage.load(fileOverride: _settingsFileOverride);
    if (_disposed || s == null) {
      return;
    }
    if (s.languageCode == 'es') {
      _language = AppLanguage.es;
    } else if (s.languageCode == 'en') {
      _language = AppLanguage.en;
    }
    if (s.visualizerMode == 'guitar') {
      _visualizerMode = VisualizerMode.guitar;
    } else if (s.visualizerMode == 'piano') {
      _visualizerMode = VisualizerMode.piano;
    }
    if (s.guitarTuningMidi != null && s.guitarTuningMidi!.isNotEmpty) {
      _guitarTuningMidi = List<int>.from(s.guitarTuningMidi!);
    }
    if (s.guitarStringMask != null &&
        s.guitarStringMask!.length == _guitarTuningMidi.length) {
      _guitarStringMask = List<bool>.from(s.guitarStringMask!);
    } else {
      _guitarStringMask = List<bool>.filled(_guitarTuningMidi.length, true);
    }
    if (s.leftHandedFretboard != null) {
      _leftHandedFretboard = s.leftHandedFretboard!;
    }
    if (s.bpm != null) {
      _bpm = s.bpm!.clamp(50, 160);
    }
    if (s.loopPlayback != null) {
      _loopPlayback = s.loopPlayback!;
    }
    if (s.drumsEnabled != null) {
      _drumsEnabled = s.drumsEnabled!;
    }
    if (s.cowdrumsGrooveId != null) {
      final CowdrumsGroove restored =
          CowdrumsEngine.grooveById(s.cowdrumsGrooveId!);
      _cowdrumsGroove = restored;
      _cowdrumsKit = restored.recommendedKit;
      _userCustomizedDrumGroove = true;
    }
    if (s.drumVolume != null) {
      _drumVolume = s.drumVolume!.clamp(0.0, 1.0);
    }
    if (s.soundEnabled != null) {
      _soundEnabled = s.soundEnabled!;
    }
    if (s.showRomanNumerals != null) {
      _showRomanNumerals = s.showRomanNumerals!;
    }
    if (s.showScaleOverlay != null) {
      _showScaleOverlay = s.showScaleOverlay!;
    }
    if (s.showTheoryInspector != null) {
      _showTheoryInspector = s.showTheoryInspector!;
    }
    if (s.activeImprovScaleIndex != null) {
      _activeImprovScaleIndex = s.activeImprovScaleIndex!.clamp(0, 8);
    }
    if (s.arpeggioMode != null) {
      _arpeggioMode = s.arpeggioMode!;
    }
    if (s.arpeggioPattern != null) {
      for (final ArpeggioPattern p in ArpeggioPattern.values) {
        if (p.name == s.arpeggioPattern) {
          _arpeggioPattern = p;
          break;
        }
      }
    }
    if (s.lastProgression != null && s.lastProgression!.isNotEmpty) {
      _progression =
          s.lastProgression!.map((ChordSpec c) => c.copyWith()).toList();
      _selectedChordIndex = 0;
      _activePresetName = s.lastActivePresetName;
    }
    if (s.isKeyLocked != null) {
      _isKeyLocked = s.isKeyLocked!;
    }
    if (s.lockedKeyTonicPc != null) {
      _lockedKeyTonicPc = MidiPitch.pitchClass(s.lockedKeyTonicPc!);
    }
    if (s.lockedKeyMode != null) {
      for (final ScaleMode mode in ScaleMode.values) {
        if (mode.name == s.lockedKeyMode) {
          _lockedKeyMode = mode;
          break;
        }
      }
    }
    _recompute();
    notifyListeners();
  }

  AppSettings _snapshotSettings() {
    return AppSettings(
      languageCode: _language.name,
      visualizerMode: _visualizerMode.name,
      guitarTuningMidi: List<int>.from(_guitarTuningMidi),
      guitarStringMask: List<bool>.from(_guitarStringMask),
      leftHandedFretboard: _leftHandedFretboard,
      bpm: _bpm,
      loopPlayback: _loopPlayback,
      drumsEnabled: _drumsEnabled,
      cowdrumsGrooveId: _cowdrumsGroove.id,
      drumVolume: _drumVolume,
      soundEnabled: _soundEnabled,
      showRomanNumerals: _showRomanNumerals,
      showScaleOverlay: _showScaleOverlay,
      showTheoryInspector: _showTheoryInspector,
      activeImprovScaleIndex: _activeImprovScaleIndex,
      arpeggioMode: _arpeggioMode,
      arpeggioPattern: _arpeggioPattern.name,
      lastProgression:
          _progression.map((ChordSpec c) => c.copyWith()).toList(),
      lastActivePresetName: _activePresetName,
      isKeyLocked: _isKeyLocked,
      lockedKeyTonicPc: _lockedKeyTonicPc,
      lockedKeyMode: _lockedKeyMode.name,
    );
  }

  void _scheduleSaveSettings() {
    if (!_persistSettings) {
      return;
    }
    _saveSettingsDebounceTimer?.cancel();
    _saveSettingsDebounceTimer = Timer(
      const Duration(milliseconds: 250),
      () {
        unawaited(
          AppSettingsStorage.save(
            _snapshotSettings(),
            fileOverride: _settingsFileOverride,
          ),
        );
      },
    );
  }

  /// Flushes current preferences immediately to disk (primarily for tests/exit).
  Future<void> saveSettingsNow() async {
    if (!_persistSettings) {
      return;
    }
    _saveSettingsDebounceTimer?.cancel();
    await AppSettingsStorage.save(
      _snapshotSettings(),
      fileOverride: _settingsFileOverride,
    );
  }

  // --- Undo / Redo ---

  _ProgressionSnapshot _captureSnapshot() {
    return _ProgressionSnapshot(
      progression: _progression.map((ChordSpec c) => c.copyWith()).toList(),
      selectedChordIndex: _selectedChordIndex,
      activePresetName: _activePresetName,
      isKeyLocked: _isKeyLocked,
      lockedKeyTonicPc: _lockedKeyTonicPc,
      lockedKeyMode: _lockedKeyMode,
    );
  }

  void _pushUndoSnapshot() {
    _undoStack.add(_captureSnapshot());
    if (_undoStack.length > _maxHistoryLength) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _restoreSnapshot(_ProgressionSnapshot snapshot) {
    stopProgressionPlayback();
    _progression =
        snapshot.progression.map((ChordSpec c) => c.copyWith()).toList();
    _selectedChordIndex = snapshot.selectedChordIndex.clamp(
      0,
      _progression.isEmpty ? 0 : _progression.length - 1,
    );
    _activePresetName = snapshot.activePresetName;
    _isKeyLocked = snapshot.isKeyLocked;
    _lockedKeyTonicPc = snapshot.lockedKeyTonicPc;
    _lockedKeyMode = snapshot.lockedKeyMode;
    _recompute();
    _scheduleSaveSettings();
  }

  /// Reverts the most recent progression or key edit (Ctrl/Cmd+Z).
  bool undo() {
    if (_undoStack.isEmpty) {
      return false;
    }
    _redoStack.add(_captureSnapshot());
    final _ProgressionSnapshot previous = _undoStack.removeLast();
    _restoreSnapshot(previous);
    notifyListeners();
    return true;
  }

  /// Re-applies the most recently undone edit (Ctrl+Y / Ctrl+Shift+Z / Cmd+Shift+Z).
  bool redo() {
    if (_redoStack.isEmpty) {
      return false;
    }
    _undoStack.add(_captureSnapshot());
    final _ProgressionSnapshot next = _redoStack.removeLast();
    _restoreSnapshot(next);
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _progressionTimer?.cancel();
    _progressionTimer = null;
    _progressionRestartDebounceTimer?.cancel();
    _progressionRestartDebounceTimer = null;
    _saveSettingsDebounceTimer?.cancel();
    _saveSettingsDebounceTimer = null;
    _audioPlayer?.dispose();
    super.dispose();
  }

  void _stopAudio() {
    final ChordAudioPlayer? audioPlayer = _audioPlayer;
    if (!_enableAudio || audioPlayer == null) {
      return;
    }
    unawaited(audioPlayer.stop());
  }

  void toggleSound() {
    _soundEnabled = !_soundEnabled;
    if (!_soundEnabled) {
      stopProgressionPlayback();
      _stopAudio();
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void playSelectedChord({bool force = false}) {
    final ChordAudioPlayer? audioPlayer = _audioPlayer;
    if (!_enableAudio || audioPlayer == null || (!_soundEnabled && !force)) {
      return;
    }
    final bool isGuitar = _visualizerMode == VisualizerMode.guitar;
    final List<int> notes = isGuitar
        ? (selectedGuitarVoicing?.activeMidiPitches.isNotEmpty == true
            ? selectedGuitarVoicing!.activeMidiPitches
            : (selectedPianoVoicing?.midiNotes ?? const <int>[]))
        : (selectedPianoVoicing?.midiNotes ?? const <int>[]);
    if (notes.isEmpty) {
      return;
    }
    unawaited(
      audioPlayer.playChord(
        midiNotes: notes,
        instrument:
            isGuitar ? SynthInstrument.guitar : SynthInstrument.piano,
        arpeggio: _arpeggioMode,
        arpeggioPattern: _arpeggioPattern,
        bpm: _bpm,
        beats: beatsForChord(_selectedChordIndex),
        lowMemoryMode: _lowMemoryMode,
      ),
    );
  }

  /// Returns the exact voiced MIDI pitches for chord [index] matching the
  /// active instrument mode (Guitar voicings in Guitar Mode, Piano otherwise).
  List<int> activeVoicingNotesAt(int index) {
    if (index < 0 || index >= _progression.length) {
      return const <int>[];
    }
    final bool isGuitar = _visualizerMode == VisualizerMode.guitar;
    if (isGuitar && index < _guitarVoicings.length) {
      final List<int> guitarNotes = _guitarVoicings[index].activeMidiPitches;
      if (guitarNotes.isNotEmpty) {
        return guitarNotes;
      }
    }
    if (index < _pianoVoicings.length) {
      return List<int>.from(_pianoVoicings[index].midiNotes);
    }
    return const <int>[];
  }

  /// Returns the voiced MIDI pitches for every chord in the active progression.
  List<List<int>> allActiveVoicingNotes() {
    return List<List<int>>.generate(
      _progression.length,
      (int i) => activeVoicingNotesAt(i),
      growable: false,
    );
  }

  /// Returns the beat duration for every chord in the active progression.
  List<int> allChordBeats() {
    return List<int>.generate(
      _progression.length,
      beatsForChord,
      growable: false,
    );
  }

  void stopProgressionPlayback() {
    _progressionTimer?.cancel();
    _progressionTimer = null;
    _progressionRestartDebounceTimer?.cancel();
    _progressionRestartDebounceTimer = null;
    if (_isPlayingProgression) {
      _isPlayingProgression = false;
      _stopAudio();
      notifyListeners();
    }
  }

  int get bpm => _bpm;
  bool get loopPlayback => _loopPlayback;
  bool get arpeggioMode => _arpeggioMode;
  ArpeggioPattern get arpeggioPattern => _arpeggioPattern;
  bool get leftHandedFretboard => _leftHandedFretboard;
  bool get showRomanNumerals => _showRomanNumerals;
  bool get drumsEnabled => _drumsEnabled;
  CowdrumsGroove get cowdrumsGroove => _cowdrumsGroove;
  CowdrumsKit get cowdrumsKit => _cowdrumsKit;
  double get drumVolume => _drumVolume;
  bool get lowMemoryMode => _lowMemoryMode;

  Future<void> _initLowMemoryDetection() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      const MethodChannel channel =
          MethodChannel('com.sniffingwizard.spellchord/updater');
      final bool? isLow = await channel.invokeMethod<bool>('isLowRamDevice');
      if (!_disposed && isLow == true && !_lowMemoryMode) {
        _lowMemoryMode = true;
        notifyListeners();
      }
    } catch (_) {}
  }

  void _scheduleProgressionRestart({bool debounced = false}) {
    if (!_isPlayingProgression) return;
    _progressionRestartDebounceTimer?.cancel();
    if (debounced) {
      _progressionRestartDebounceTimer = Timer(
        const Duration(milliseconds: 180),
        () {
          if (_isPlayingProgression) {
            _startProgressionPlayback();
          }
        },
      );
    } else {
      _startProgressionPlayback();
    }
  }

  void toggleDrumsEnabled() {
    _drumsEnabled = !_drumsEnabled;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart();
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void cycleCowdrumsGroove() {
    final List<CowdrumsGroove> all = CowdrumsEngine.availableGrooves;
    final int idx =
        all.indexWhere((CowdrumsGroove g) => g.id == _cowdrumsGroove.id);
    final CowdrumsGroove next = all[(idx + 1) % all.length];
    setCowdrumsGroove(next);
  }

  void setCowdrumsGroove(CowdrumsGroove groove, {bool syncBpm = false}) {
    _cowdrumsGroove = groove;
    _cowdrumsKit = groove.recommendedKit;
    if (syncBpm) {
      _bpm = groove.recommendedBpm.clamp(50, 160);
    }
    _userCustomizedDrumGroove = true;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart();
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void matchGrooveBpm() {
    setBpm(_cowdrumsGroove.recommendedBpm);
  }

  void setDrumVolume(double value) {
    final double clamped = value.clamp(0.0, 1.0);
    if ((_drumVolume - clamped).abs() < 0.005) return;
    _drumVolume = clamped;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart(debounced: true);
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  int beatsForChord(int index) {
    if (index < 0 || index >= _progression.length) {
      return ChordSpec.defaultBeats;
    }
    return _progression[index].beats;
  }

  void setChordBeats(int index, int beats) {
    if (index < 0 || index >= _progression.length) return;
    final int normalized = ChordSpec.normalizeBeats(beats);
    if (_progression[index].beats == normalized) return;
    _pushUndoSnapshot();
    _progression[index] = _progression[index].copyWith(beats: normalized);
    _activePresetName = null;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart();
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  /// Cycles chord duration through 4 -> 2 -> 1 -> 8 -> 4 beats.
  void cycleChordBeats(int index) {
    if (index < 0 || index >= _progression.length) return;
    final int current = _progression[index].beats;
    final int next = switch (current) {
      4 => 2,
      2 => 1,
      1 => 8,
      _ => 4,
    };
    setChordBeats(index, next);
  }

  void toggleChordBeats(int index) => cycleChordBeats(index);

  void setBpm(int value) {
    final int clamped = value.clamp(50, 160);
    if (_bpm == clamped) return;
    _bpm = clamped;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart(debounced: true);
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void toggleLoopPlayback() {
    _loopPlayback = !_loopPlayback;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart();
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void toggleArpeggioMode() {
    _arpeggioMode = !_arpeggioMode;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart();
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void setArpeggioPattern(ArpeggioPattern pattern) {
    if (_arpeggioPattern == pattern) {
      return;
    }
    _arpeggioPattern = pattern;
    if (_isPlayingProgression) {
      _scheduleProgressionRestart();
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void toggleLeftHandedFretboard() {
    _leftHandedFretboard = !_leftHandedFretboard;
    _scheduleSaveSettings();
    notifyListeners();
  }

  void toggleShowRomanNumerals() {
    _showRomanNumerals = !_showRomanNumerals;
    _scheduleSaveSettings();
    notifyListeners();
  }

  void toggleScaleOverlay() {
    _showScaleOverlay = !_showScaleOverlay;
    _scheduleSaveSettings();
    notifyListeners();
  }

  void selectImprovScale(int index, {bool enableOverlay = true}) {
    final List<ImprovisationScaleRecommendation> all = allImprovRecommendations;
    if (all.isEmpty) {
      return;
    }
    final int clamped = index.clamp(0, all.length - 1);
    if (_activeImprovScaleIndex == clamped &&
        _showScaleOverlay &&
        enableOverlay) {
      _showScaleOverlay = false;
    } else {
      _activeImprovScaleIndex = clamped;
      if (enableOverlay) {
        _showScaleOverlay = true;
      }
    }
    _scheduleSaveSettings();
    notifyListeners();
  }

  void toggleTheoryInspector() {
    _showTheoryInspector = !_showTheoryInspector;
    _scheduleSaveSettings();
    notifyListeners();
  }

  void setShowTheoryInspector(bool show) {
    if (_showTheoryInspector == show) return;
    _showTheoryInspector = show;
    _scheduleSaveSettings();
    notifyListeners();
  }

  void _scheduleUiChordHighlight() {
    _progressionTimer?.cancel();
    if (!_isPlayingProgression || _progression.isEmpty) return;
    final int beats = beatsForChord(_selectedChordIndex);
    final int stepMs = ((60000 / _bpm) * beats).round().clamp(250, 10000);
    _progressionTimer = Timer(
      Duration(milliseconds: stepMs),
      () {
        if (!_isPlayingProgression) return;
        if (_selectedChordIndex + 1 >= _progression.length) {
          if (_loopPlayback) {
            _selectedChordIndex = 0;
            _recomputeSelectionDetails();
            notifyListeners();
            _scheduleUiChordHighlight();
          } else if (!_enableAudio || _audioPlayer == null) {
            stopProgressionPlayback();
          }
          return;
        }
        _selectedChordIndex += 1;
        _recomputeSelectionDetails();
        notifyListeners();
        _scheduleUiChordHighlight();
      },
    );
  }

  void _startProgressionPlayback() {
    _progressionTimer?.cancel();
    _progressionRestartDebounceTimer?.cancel();
    if (!_isPlayingProgression || _progression.isEmpty) return;

    _selectedChordIndex = 0;
    _recomputeSelectionDetails();
    notifyListeners();

    final ChordAudioPlayer? audioPlayer = _audioPlayer;
    if (!_enableAudio || audioPlayer == null) {
      _scheduleUiChordHighlight();
      return;
    }

    final bool isGuitar = _visualizerMode == VisualizerMode.guitar;
    final List<List<int>> chordMidiNotes = allActiveVoicingNotes();
    final List<int> chordBeats = allChordBeats();

    unawaited(
      audioPlayer.playProgression(
        chordMidiNotes: chordMidiNotes,
        chordBeats: chordBeats,
        instrument:
            isGuitar ? SynthInstrument.guitar : SynthInstrument.piano,
        arpeggio: _arpeggioMode,
        arpeggioPattern: _arpeggioPattern,
        bpm: _bpm,
        drumGroove: _drumsEnabled ? _cowdrumsGroove : null,
        drumKit: _cowdrumsKit,
        drumVolume: _drumVolume,
        lowMemoryMode: _lowMemoryMode,
        loop: _loopPlayback,
        onStarted: () {
          if (_isPlayingProgression) {
            _scheduleUiChordHighlight();
          }
        },
        onComplete: () {
          if (_isPlayingProgression && !_loopPlayback) {
            stopProgressionPlayback();
          }
        },
      ),
    );
  }

  void togglePlayProgression() {
    if (_isPlayingProgression) {
      stopProgressionPlayback();
      return;
    }
    if (_progression.isEmpty) {
      return;
    }
    if (!_soundEnabled) {
      _soundEnabled = true;
    }
    _isPlayingProgression = true;
    _startProgressionPlayback();
  }

  void setLanguage(AppLanguage lang) {
    if (_language == lang) return;
    _language = lang;
    _recomputeSelectionDetails();
    _scheduleSaveSettings();
    notifyListeners();
  }

  void toggleLanguage() {
    setLanguage(_language == AppLanguage.en ? AppLanguage.es : AppLanguage.en);
  }

  List<ChordSpec> get progression => List<ChordSpec>.unmodifiable(_progression);
  int get selectedChordIndex => _selectedChordIndex;

  ChordSpec? get selectedChord =>
      (_selectedChordIndex >= 0 && _selectedChordIndex < _progression.length)
          ? _progression[_selectedChordIndex]
          : null;

  bool get isKeyLocked => _isKeyLocked;
  int get lockedKeyTonicPc => _lockedKeyTonicPc;
  ScaleMode get lockedKeyMode => _lockedKeyMode;
  KeySignatureResult get detectedKey => _detectedKey;

  int get activeKeyTonicPc =>
      _isKeyLocked ? _lockedKeyTonicPc : _detectedKey.tonicPc;
  ScaleMode get activeKeyMode =>
      _isKeyLocked ? _lockedKeyMode : _detectedKey.mode;

  bool get preferFlats =>
      _flatKeyTonics.contains(activeKeyTonicPc) ||
      activeKeyMode == ScaleMode.aeolian ||
      activeKeyMode == ScaleMode.dorian ||
      activeKeyMode == ScaleMode.phrygian ||
      activeKeyMode == ScaleMode.locrian;

  List<HarmonicAnalysisResult> get analyses =>
      List<HarmonicAnalysisResult>.unmodifiable(_analyses);
  List<ChordVoicing> get pianoVoicings =>
      List<ChordVoicing>.unmodifiable(_pianoVoicings);
  List<ChordVoicing> get candidateInversionsForSelected =>
      List<ChordVoicing>.unmodifiable(_candidateInversionsForSelected);
  List<ChordVoicing> get allRankedForSelected =>
      List<ChordVoicing>.unmodifiable(_allRankedForSelected);

  ChordVoicing? get selectedPianoVoicing =>
      (_selectedChordIndex >= 0 && _selectedChordIndex < _pianoVoicings.length)
          ? _pianoVoicings[_selectedChordIndex]
          : null;

  ChordVoicing? get previousPianoVoicing =>
      (_selectedChordIndex > 0 && _selectedChordIndex - 1 < _pianoVoicings.length)
          ? _pianoVoicings[_selectedChordIndex - 1]
          : null;

  HarmonicAnalysisResult? get selectedAnalysis =>
      (_selectedChordIndex >= 0 && _selectedChordIndex < _analyses.length)
          ? _analyses[_selectedChordIndex]
          : null;

  List<BorrowedChordSuggestion> get modalSuggestionsForSelected {
    if (_modalFilterMode == null) {
      return List<BorrowedChordSuggestion>.unmodifiable(
        _modalSuggestionsForSelected,
      );
    }
    return List<BorrowedChordSuggestion>.unmodifiable(
      _modalSuggestionsForSelected.where(
        (BorrowedChordSuggestion s) =>
            s.allSourceModes.contains(_modalFilterMode),
      ),
    );
  }

  List<BorrowedChordSuggestion> get allModalSuggestionsForSelected =>
      List<BorrowedChordSuggestion>.unmodifiable(_modalSuggestionsForSelected);

  ScaleMode? get modalFilterMode => _modalFilterMode;

  VisualizerMode get visualizerMode => _visualizerMode;
  List<int> get guitarTuningMidi => List<int>.unmodifiable(_guitarTuningMidi);
  List<bool> get guitarStringMask => List<bool>.unmodifiable(_guitarStringMask);
  List<GuitarVoicing> get guitarVoicings =>
      List<GuitarVoicing>.unmodifiable(_guitarVoicings);
  List<GuitarVoicing> get candidateGuitarVoicingsForSelected =>
      List<GuitarVoicing>.unmodifiable(_candidateGuitarVoicingsForSelected);

  int get selectedGuitarVoicingPositionIndex {
    final ChordSpec? current = selectedChord;
    final int count = _candidateGuitarVoicingsForSelected.length;
    if (current == null || count <= 0) {
      return 0;
    }
    return current.guitarVoicingIndex % count;
  }

  GuitarVoicing? get selectedGuitarVoicing =>
      (_selectedChordIndex >= 0 && _selectedChordIndex < _guitarVoicings.length)
          ? _guitarVoicings[_selectedChordIndex]
          : null;

  int get totalProgressionSemitoneCost => _pianoVoicings.fold<int>(
        0,
        (int sum, ChordVoicing v) => sum + v.totalSemitoneDistance,
      );

  List<String> get userPresetNames =>
      List<String>.unmodifiable(_userPresets.keys);

  List<String> get allPresetNames => <String>[
        ..._userPresets.keys,
        ...presetNames.where((String p) => !_userPresets.containsKey(p)),
      ];

  String? get activePresetName => _activePresetName;

  bool isUserPreset(String name) => _userPresets.containsKey(name);

  Future<void> _initUserPresets() async {
    final Map<String, List<ChordSpec>> loaded =
        await PresetStorage.loadUserPresets();
    if (_disposed || loaded.isEmpty) {
      return;
    }
    _userPresets
      ..clear()
      ..addAll(loaded);
    notifyListeners();
  }

  // --- Progression Mutations ---

  void selectChord(int index) {
    if (index < 0 || index >= _progression.length) {
      return;
    }
    stopProgressionPlayback();
    if (_selectedChordIndex == index) {
      playSelectedChord();
      return;
    }
    _selectedChordIndex = index;
    _recomputeSelectionDetails();
    notifyListeners();
    playSelectedChord();
  }

  void addChord(ChordSpec chord) {
    stopProgressionPlayback();
    _pushUndoSnapshot();
    _progression.add(chord);
    _activePresetName = null;
    _selectedChordIndex = _progression.length - 1;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    playSelectedChord();
  }

  void updateChordAt(int index, ChordSpec updated) {
    if (index < 0 || index >= _progression.length) {
      return;
    }
    stopProgressionPlayback();
    _pushUndoSnapshot();
    _progression[index] = updated;
    _activePresetName = null;
    _selectedChordIndex = index;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    playSelectedChord();
  }

  void duplicateChordAt(int index) {
    if (index < 0 || index >= _progression.length) {
      return;
    }
    stopProgressionPlayback();
    _pushUndoSnapshot();
    final ChordSpec copy = _progression[index].copyWith(
      id: 'dup_${DateTime.now().microsecondsSinceEpoch}_$index',
    );
    _progression.insert(index + 1, copy);
    _activePresetName = null;
    _selectedChordIndex = index + 1;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    playSelectedChord();
  }

  /// Flips a Major chord to Minor (or Minor to Major) while adapting its 7th
  /// quality naturally (e.g., Gmaj7 <-> Gm7, C <-> Cm).
  void toggleChordQualityAt(int index) {
    if (index < 0 || index >= _progression.length) {
      return;
    }
    final ChordSpec current = _progression[index];
    if (current.triad != TriadQuality.major &&
        current.triad != TriadQuality.minor) {
      return;
    }
    stopProgressionPlayback();
    _pushUndoSnapshot();

    final bool toMinor = current.triad == TriadQuality.major;
    final TriadQuality nextTriad =
        toMinor ? TriadQuality.minor : TriadQuality.major;
    final SeventhQuality nextSeventh = switch (current.seventh) {
      SeventhQuality.none => SeventhQuality.none,
      SeventhQuality.major7 || SeventhQuality.dominant7 when toMinor =>
        SeventhQuality.minor7,
      SeventhQuality.minor7 when !toMinor => SeventhQuality.major7,
      _ => current.seventh,
    };

    _progression[index] = current.copyWith(
      triad: nextTriad,
      seventh: nextSeventh,
      clearManualInversion: true,
      voicingVariantIndex: 0,
      guitarVoicingIndex: 0,
    );
    _activePresetName = null;
    _selectedChordIndex = index;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    playSelectedChord();
  }

  /// Inserts the secondary dominant (V7 of the chord at [index]) directly
  /// before it in the progression.
  void insertSecondaryDominantBefore(int index) {
    if (index < 0 || index >= _progression.length) {
      return;
    }
    stopProgressionPlayback();
    _pushUndoSnapshot();

    final int targetRoot = _progression[index].normalizedRootPc;
    final int dominantRoot = (targetRoot + 7) % 12;
    final ChordSpec secDom = ChordSpec.dominant7(
      dominantRoot,
      id: 'secdom_${DateTime.now().microsecondsSinceEpoch}_$index',
    );

    _progression.insert(index, secDom);
    _activePresetName = null;
    _selectedChordIndex = index;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    playSelectedChord();
  }

  void removeChordAt(int index) {
    if (_progression.length <= 1 || index < 0 || index >= _progression.length) {
      return;
    }
    _pushUndoSnapshot();
    _progression.removeAt(index);
    _activePresetName = null;
    if (_selectedChordIndex >= _progression.length) {
      _selectedChordIndex = _progression.length - 1;
    }
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
  }

  void reorderChord(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _progression.length ||
        newIndex < 0 ||
        newIndex >= _progression.length ||
        oldIndex == newIndex) {
      return;
    }
    _pushUndoSnapshot();
    final ChordSpec item = _progression.removeAt(oldIndex);
    _progression.insert(newIndex, item);
    _activePresetName = null;
    _selectedChordIndex = newIndex;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
  }

  void loadPresetProgression(String presetName) {
    _pushUndoSnapshot();
    final List<ChordSpec>? custom = _userPresets[presetName];
    if (custom != null) {
      _progression = custom.map((ChordSpec c) => c.copyWith()).toList();
    } else {
      _progression = _buildPreset(presetName);
    }
    _activePresetName = presetName;
    if (!_userCustomizedDrumGroove) {
      final CowdrumsGroove matched =
          CowdrumsEngine.autoGrooveForPreset(presetName);
      _cowdrumsGroove = matched;
      _cowdrumsKit = matched.recommendedKit;
    }
    _selectedChordIndex = 0;
    _isKeyLocked = false;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
  }

  /// Saves the active progression as a named custom preset and persists it.
  Future<void> saveUserPreset(String name, {bool persist = true}) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty || _progression.isEmpty) {
      return;
    }
    _userPresets[trimmed] =
        _progression.map((ChordSpec c) => c.copyWith()).toList();
    _activePresetName = trimmed;
    _scheduleSaveSettings();
    notifyListeners();
    if (persist) {
      await PresetStorage.saveUserPresets(_userPresets);
    }
  }

  /// Deletes a saved custom preset by [name] and updates persisted storage.
  Future<void> deleteUserPreset(String name, {bool persist = true}) async {
    if (!_userPresets.containsKey(name)) {
      return;
    }
    _userPresets.remove(name);
    if (_activePresetName == name) {
      _activePresetName = null;
    }
    _scheduleSaveSettings();
    notifyListeners();
    if (persist) {
      await PresetStorage.saveUserPresets(_userPresets);
    }
  }

  // --- Inversion, Voice Leading & Guitar Shape Overrides ---

  void setManualInversion(int chordIndex, int? inversionIndex) {
    if (chordIndex < 0 || chordIndex >= _progression.length) {
      return;
    }
    _pushUndoSnapshot();
    final ChordSpec current = _progression[chordIndex];
    _progression[chordIndex] = inversionIndex == null
        ? current.copyWith(
            clearManualInversion: true,
            voicingVariantIndex: 0,
            guitarVoicingIndex: 0,
          )
        : current.copyWith(
            manualInversion:
                ((inversionIndex % current.inversionCount) +
                        current.inversionCount) %
                    current.inversionCount,
            voicingVariantIndex: 0,
            guitarVoicingIndex: 0,
          );
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    if (chordIndex == _selectedChordIndex) {
      playSelectedChord();
    }
  }

  void stepInversion(int chordIndex, int delta) {
    if (chordIndex < 0 ||
        chordIndex >= _progression.length ||
        chordIndex >= _pianoVoicings.length) {
      return;
    }
    final ChordSpec current = _progression[chordIndex];
    final int currentInv =
        current.manualInversion ?? _pianoVoicings[chordIndex].inversionIndex;
    final int count = current.inversionCount.clamp(1, 12);
    final int nextInv = ((currentInv + delta) % count + count) % count;
    setManualInversion(chordIndex, nextInv);
  }

  /// Cycles alternate playable guitar fretboard shapes/positions for [chordIndex].
  void stepGuitarVoicing(int chordIndex, int delta) {
    if (chordIndex < 0 || chordIndex >= _progression.length) {
      return;
    }
    final List<GuitarVoicing> candidates = chordIndex == _selectedChordIndex
        ? _candidateGuitarVoicingsForSelected
        : _candidatesForGuitarChord(chordIndex);
    if (candidates.length <= 1) {
      return;
    }
    _pushUndoSnapshot();
    final ChordSpec current = _progression[chordIndex];
    final int count = candidates.length;
    final int nextIdx =
        (((current.guitarVoicingIndex % count) + delta) % count + count) %
            count;
    _progression[chordIndex] = current.copyWith(guitarVoicingIndex: nextIdx);
    _recomputeGuitarVoicings();
    _recomputeSelectionDetails();
    _scheduleSaveSettings();
    notifyListeners();
    if (chordIndex == _selectedChordIndex) {
      playSelectedChord();
    }
  }

  void cycleVoicingVariant(int chordIndex) {
    if (chordIndex < 0 || chordIndex >= _progression.length) {
      return;
    }
    _pushUndoSnapshot();
    final ChordSpec current = _progression[chordIndex];
    final int totalAvailable = _allRankedForSelected.isEmpty
        ? 1
        : _allRankedForSelected.length.clamp(1, 8);
    final int nextVariant = (current.voicingVariantIndex + 1) % totalAvailable;
    _progression[chordIndex] = current.copyWith(voicingVariantIndex: nextVariant);
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    if (chordIndex == _selectedChordIndex) {
      playSelectedChord();
    }
  }

  void resetAllInversionsToOptimal() {
    _pushUndoSnapshot();
    for (int i = 0; i < _progression.length; i++) {
      _progression[i] = _progression[i].copyWith(
        clearManualInversion: true,
        voicingVariantIndex: 0,
        guitarVoicingIndex: 0,
      );
    }
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
  }

  // --- Key Center & Modal Interchange Controls ---

  void toggleKeyLock() {
    if (!_isKeyLocked) {
      _lockedKeyTonicPc = _detectedKey.tonicPc;
      _lockedKeyMode = _detectedKey.mode;
      _isKeyLocked = true;
    } else {
      _isKeyLocked = false;
    }
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
  }

  void setLockedKey(int tonicPc, ScaleMode mode) {
    final int oldTonic = activeKeyTonicPc;
    final ScaleMode oldMode = activeKeyMode;
    final int newTonic = MidiPitch.pitchClass(tonicPc);

    if (newTonic != oldTonic || mode != oldMode) {
      _pushUndoSnapshot();
      _progression = _transposeAndAdaptProgression(
        progression: _progression,
        oldTonicPc: oldTonic,
        oldMode: oldMode,
        newTonicPc: newTonic,
        newMode: mode,
      );
    }

    _lockedKeyTonicPc = newTonic;
    _lockedKeyMode = mode;
    _isKeyLocked = true;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
  }

  List<ChordSpec> _transposeAndAdaptProgression({
    required List<ChordSpec> progression,
    required int oldTonicPc,
    required ScaleMode oldMode,
    required int newTonicPc,
    required ScaleMode newMode,
  }) {
    final int deltaSemitones = (newTonicPc - oldTonicPc + 12) % 12;

    // Pure transposition when the scale/mode is unchanged.
    if (oldMode == newMode) {
      return progression
          .map(
            (ChordSpec chord) => chord.copyWith(
              rootPc: (chord.normalizedRootPc + deltaSemitones) % 12,
            ),
          )
          .toList();
    }

    final List<int> oldIntervals = oldMode.semitoneIntervals;
    final List<int> newIntervals = newMode.semitoneIntervals;

    return progression.map((ChordSpec chord) {
      final int rel = (chord.normalizedRootPc - oldTonicPc + 12) % 12;
      final int deg = oldIntervals.indexOf(rel);

      if (deg >= 0) {
        final int oldRootOff = oldIntervals[deg];
        final int oldThird =
            (oldIntervals[(deg + 2) % 7] - oldRootOff + 12) % 12;
        final int oldFifth =
            (oldIntervals[(deg + 4) % 7] - oldRootOff + 12) % 12;
        final int oldSev =
            (oldIntervals[(deg + 6) % 7] - oldRootOff + 12) % 12;

        final TriadQuality oldDiatonicTriad =
            _diatonicTriadForIntervals(oldThird, oldFifth);
        final SeventhQuality oldDiatonicSeventh =
            _diatonicSeventhForIntervals(oldDiatonicTriad, oldSev);

        final bool isSus = chord.triad == TriadQuality.sus2 ||
            chord.triad == TriadQuality.sus4;
        final bool triadMatches = chord.triad == oldDiatonicTriad ||
            (isSus && oldDiatonicTriad != TriadQuality.diminished);
        final bool seventhMatches = chord.seventh == SeventhQuality.none ||
            chord.seventh == oldDiatonicSeventh;

        if (triadMatches && seventhMatches && chord.alterations.isEmpty) {
          final int newRootOff = newIntervals[deg];
          final int newRootPc = (newTonicPc + newRootOff) % 12;
          final int newThird =
              (newIntervals[(deg + 2) % 7] - newRootOff + 12) % 12;
          final int newFifth =
              (newIntervals[(deg + 4) % 7] - newRootOff + 12) % 12;
          final int newSev =
              (newIntervals[(deg + 6) % 7] - newRootOff + 12) % 12;

          final TriadQuality newDiatonicTriad =
              _diatonicTriadForIntervals(newThird, newFifth);
          final SeventhQuality newDiatonicSeventh =
              _diatonicSeventhForIntervals(newDiatonicTriad, newSev);

          final TriadQuality updatedTriad =
              (isSus && newDiatonicTriad != TriadQuality.diminished)
                  ? chord.triad
                  : newDiatonicTriad;
          final SeventhQuality updatedSeventh =
              chord.seventh == SeventhQuality.none
                  ? SeventhQuality.none
                  : newDiatonicSeventh;

          final Set<ChordExtension> updatedExtensions =
              updatedTriad == TriadQuality.diminished
                  ? chord.extensions
                      .where(
                        (ChordExtension e) =>
                            e != ChordExtension.ninth &&
                            e != ChordExtension.add9 &&
                            e != ChordExtension.thirteenth,
                      )
                      .toSet()
                  : chord.extensions;

          return chord.copyWith(
            rootPc: newRootPc,
            triad: updatedTriad,
            seventh: updatedSeventh,
            extensions: Set<ChordExtension>.unmodifiable(updatedExtensions),
          );
        }
      }

      // Secondary dominant targeting a scale degree of oldMode: keep it
      // targeting the corresponding degree in newMode.
      final bool isDomStructure = (chord.triad == TriadQuality.major ||
              chord.triad == TriadQuality.sus4) &&
          (chord.seventh == SeventhQuality.none ||
              chord.seventh == SeventhQuality.dominant7);
      if (isDomStructure) {
        final int targetRel = (rel + 5) % 12;
        final int targetDeg = oldIntervals.indexOf(targetRel);
        if (targetDeg > 0) {
          final int newTargetRootPc =
              (newTonicPc + newIntervals[targetDeg]) % 12;
          return chord.copyWith(
            rootPc: (newTargetRootPc + 7) % 12,
          );
        }
      }

      // Non-diatonic / borrowed / passing chords transpose relative to tonic.
      return chord.copyWith(
        rootPc: (chord.normalizedRootPc + deltaSemitones) % 12,
      );
    }).toList();
  }

  static TriadQuality _diatonicTriadForIntervals(int third, int fifth) {
    if (third == 4 && fifth == 7) {
      return TriadQuality.major;
    }
    if (third == 3 && fifth == 7) {
      return TriadQuality.minor;
    }
    if (third == 3 && fifth == 6) {
      return TriadQuality.diminished;
    }
    if (third == 4 && fifth == 8) {
      return TriadQuality.augmented;
    }
    return TriadQuality.major;
  }

  static SeventhQuality _diatonicSeventhForIntervals(
    TriadQuality triad,
    int seventhSemitones,
  ) {
    if (triad == TriadQuality.major) {
      return seventhSemitones == 11
          ? SeventhQuality.major7
          : SeventhQuality.dominant7;
    }
    if (triad == TriadQuality.minor) {
      return seventhSemitones == 11
          ? SeventhQuality.minorMajor7
          : SeventhQuality.minor7;
    }
    if (triad == TriadQuality.diminished) {
      return seventhSemitones == 9
          ? SeventhQuality.diminished7
          : SeventhQuality.halfDiminished7;
    }
    return SeventhQuality.dominant7;
  }

  void substituteWithBorrowedChord(BorrowedChordSuggestion suggestion) {
    if (_selectedChordIndex < 0 || _selectedChordIndex >= _progression.length) {
      return;
    }
    stopProgressionPlayback();
    _pushUndoSnapshot();
    final ChordSpec old = _progression[_selectedChordIndex];
    _progression[_selectedChordIndex] = suggestion.chord.copyWith(
      id: old.id,
      beats: old.beats,
      clearManualInversion: true,
      voicingVariantIndex: 0,
      guitarVoicingIndex: 0,
    );
    _activePresetName = null;
    _recompute();
    _scheduleSaveSettings();
    notifyListeners();
    playSelectedChord();
  }

  void setModalFilter(ScaleMode? mode) {
    _modalFilterMode = mode;
    notifyListeners();
  }

  // --- Instrument Visualizer & Guitar Mask Controls ---

  void setVisualizerMode(VisualizerMode mode) {
    if (_visualizerMode == mode) {
      return;
    }
    _visualizerMode = mode;
    _scheduleSaveSettings();
    notifyListeners();
    if (_isPlayingProgression) {
      _scheduleProgressionRestart();
    } else {
      playSelectedChord();
    }
  }

  void toggleGuitarString(int stringIndex) {
    if (stringIndex < 0 || stringIndex >= _guitarStringMask.length) {
      return;
    }
    _guitarStringMask[stringIndex] = !_guitarStringMask[stringIndex];
    _recomputeGuitarVoicings();
    _recomputeSelectionDetails();
    _scheduleSaveSettings();
    notifyListeners();
  }

  void applyGuitarStringMaskPreset(List<bool> mask) {
    if (mask.length != _guitarTuningMidi.length) {
      _guitarStringMask = List<bool>.generate(
        _guitarTuningMidi.length,
        (int i) => i < mask.length ? mask[i] : true,
      );
    } else {
      _guitarStringMask = List<bool>.from(mask);
    }
    _recomputeGuitarVoicings();
    _recomputeSelectionDetails();
    _scheduleSaveSettings();
    notifyListeners();
  }

  void applyGuitarTuningPreset(List<int> tuningMidi) {
    _guitarTuningMidi = List<int>.from(tuningMidi);
    if (_guitarStringMask.length != _guitarTuningMidi.length) {
      _guitarStringMask =
          List<bool>.filled(_guitarTuningMidi.length, true);
    }
    _recomputeGuitarVoicings();
    _recomputeSelectionDetails();
    _scheduleSaveSettings();
    notifyListeners();
  }

  void adjustGuitarStringTuning(int stringIndex, int deltaSemitones) {
    if (stringIndex < 0 || stringIndex >= _guitarTuningMidi.length) {
      return;
    }
    _guitarTuningMidi[stringIndex] = MidiPitch.clampMidi(
      _guitarTuningMidi[stringIndex] + deltaSemitones,
    );
    _recomputeGuitarVoicings();
    _recomputeSelectionDetails();
    _scheduleSaveSettings();
    notifyListeners();
  }

  // --- Internal Recomputation ---

  void _recompute() {
    _detectedKey = HarmonicAnalyzer.detectKeyCenter(_progression);
    _analyses = HarmonicAnalyzer.analyzeProgression(
      progression: _progression,
      keyTonicPc: activeKeyTonicPc,
      keyMode: activeKeyMode,
    );
    _pianoVoicings = VoiceLeadingEngine.solveProgression(_progression);
    _recomputeGuitarVoicings();
    _recomputeSelectionDetails();
  }

  void _recomputeGuitarVoicings() {
    final List<int> activeInversions = _pianoVoicings
        .map((ChordVoicing v) => v.inversionIndex)
        .toList();
    _guitarVoicings = GuitarVoicingSolver.solveProgression(
      progression: _progression,
      openStringMidi: _guitarTuningMidi,
      stringMask: _guitarStringMask,
      targetInversions: activeInversions,
    );
  }

  List<GuitarVoicing> _candidatesForGuitarChord(int index) {
    if (index < 0 || index >= _progression.length) {
      return const <GuitarVoicing>[];
    }
    final ChordSpec chord = _progression[index];
    final int? forcedInv = chord.manualInversion ??
        (index < _pianoVoicings.length
            ? _pianoVoicings[index].inversionIndex
            : null);
    final List<int>? prevGuitarMidi =
        (index > 0 && (index - 1) < _guitarVoicings.length)
            ? _guitarVoicings[index - 1].activeMidiPitches
            : null;
    return GuitarVoicingSolver.solveChordCandidates(
      chord: chord,
      openStringMidi: _guitarTuningMidi,
      stringMask: _guitarStringMask,
      targetInversion: forcedInv,
      previousGuitarMidi:
          prevGuitarMidi != null && prevGuitarMidi.isNotEmpty
              ? prevGuitarMidi
              : null,
    );
  }

  void _recomputeSelectionDetails() {
    final ChordSpec? current = selectedChord;
    if (current == null) {
      _candidateInversionsForSelected = <ChordVoicing>[];
      _allRankedForSelected = <ChordVoicing>[];
      _candidateGuitarVoicingsForSelected = <GuitarVoicing>[];
      _modalSuggestionsForSelected = <BorrowedChordSuggestion>[];
      _improvInsight = ImprovisationScaleEngine.analyze(
        progression: _progression,
        analyses: _analyses,
        selectedChordIndex: _selectedChordIndex,
        keyTonicPc: activeKeyTonicPc,
        keyMode: activeKeyMode,
        preferFlat: preferFlats,
        isEs: _language == AppLanguage.es,
      );
      return;
    }

    final List<int>? prevMidi = previousPianoVoicing?.midiNotes;
    _candidateInversionsForSelected = VoiceLeadingEngine.bestVoicingPerInversion(
      current,
      previousMidi: prevMidi,
    );
    _allRankedForSelected = VoiceLeadingEngine.rankVoicingsForChord(
      current,
      previousMidi: prevMidi,
      forcedInversion: current.manualInversion,
    );
    _candidateGuitarVoicingsForSelected =
        _candidatesForGuitarChord(_selectedChordIndex);

    _modalSuggestionsForSelected =
        ModalInterchangeExplorer.exploreBorrowedChords(
      keyTonicPc: activeKeyTonicPc,
      keyMode: activeKeyMode,
      selectedChord: current,
      previousMidi: prevMidi,
      preferFlat: preferFlats,
    );

    _improvInsight = ImprovisationScaleEngine.analyze(
      progression: _progression,
      analyses: _analyses,
      selectedChordIndex: _selectedChordIndex,
      keyTonicPc: activeKeyTonicPc,
      keyMode: activeKeyMode,
      preferFlat: preferFlats,
      isEs: _language == AppLanguage.es,
    );
  }

  List<ChordSpec> _buildPreset(String presetName) {
    switch (presetName) {
      case 'Pop Anthem + Minor iv':
        return <ChordSpec>[
          ChordSpec.major(0, id: 'pop_1'), // C (I)
          ChordSpec.major(7, id: 'pop_2'), // G (V)
          ChordSpec.minor(9, id: 'pop_3'), // Am (vi)
          ChordSpec.major(5, id: 'pop_4'), // F (IV)
          ChordSpec.minor(5, id: 'pop_5'), // Fm (iv borrowed from C Aeolian)
          ChordSpec.major(0, id: 'pop_6'), // C (I)
        ];
      case '50s / Soul Turnaround':
        return <ChordSpec>[
          ChordSpec.major(7, id: 'soul_1'), // G (I)
          ChordSpec.minor7(4, id: 'soul_2'), // Em7 (vi7)
          ChordSpec.minor7(9, id: 'soul_3'), // Am7 (ii7)
          ChordSpec.dominant7(2, id: 'soul_4'), // D7 (V7)
        ];
      case 'Andalusian Cadence':
        return <ChordSpec>[
          ChordSpec.minor(9, id: 'and_1'), // Am (i)
          ChordSpec.major(7, id: 'and_2'), // G (bVII)
          ChordSpec.major7(5, id: 'and_3'), // Fmaj7 (bVIΔ7)
          ChordSpec.dominant7(4, id: 'and_4'), // E7 (V7 Harmonic Minor)
        ];
      case 'Dream Pop':
        return <ChordSpec>[
          ChordSpec.major7(7, id: 'dpn_1'), // Gmaj7 (IVΔ7)
          ChordSpec.minor7(6, id: 'dpn_2'), // F#m7 (iii7)
          ChordSpec.minor7(4, id: 'dpn_3'), // Em7 (ii7)
          ChordSpec.major7(2, id: 'dpn_4').copyWith(
            manualInversion: 2,
          ), // Dmaj7/A (IΔ7, 2nd inversion)
        ];
      case 'Royal Road (J-Pop)':
        return <ChordSpec>[
          ChordSpec.major7(5, id: 'rr_1'), // Fmaj7 (IVΔ7)
          ChordSpec.dominant7(7, id: 'rr_2'), // G7 (V7)
          ChordSpec.minor7(4, id: 'rr_3'), // Em7 (iii7)
          ChordSpec.minor7(9, id: 'rr_4'), // Am7 (vi7)
          ChordSpec.minor7(2, id: 'rr_5'), // Dm7 (ii7)
          ChordSpec.dominant7(7, id: 'rr_6'), // G7 (V7)
          ChordSpec.major7(0, id: 'rr_7'), // Cmaj7 (IΔ7)
        ];
      case 'Marusa (Just the Two of Us)':
        return <ChordSpec>[
          ChordSpec.major7(5, id: 'mar_1'), // Fmaj7 (IVΔ7)
          ChordSpec.minor7(4, id: 'mar_2'), // Em7 (iii7)
          ChordSpec.minor7(9, id: 'mar_3'), // Am7 (vi7)
          ChordSpec.minor7(7, id: 'mar_4'), // Gm7 (v7)
          ChordSpec.dominant7(0, id: 'mar_5'), // C7 (I7 -> IV)
        ];
      case 'Bossa Nova Turnaround':
        return <ChordSpec>[
          ChordSpec.major7(5, id: 'bn_1'), // Fmaj7 (IΔ7)
          ChordSpec.dominant7(
            7,
            id: 'bn_2',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // G9 (V9/V / II9)
          ChordSpec.minor7(7, id: 'bn_3'), // Gm7 (ii7)
          ChordSpec.dominant7(
            0,
            id: 'bn_4',
            extensions: const <ChordExtension>{ChordExtension.thirteenth},
          ), // C13 (V13)
          ChordSpec.major7(
            5,
            id: 'bn_5',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // Fmaj9 (IΔ9)
        ];
      case 'Modal Interchange':
        return <ChordSpec>[
          ChordSpec.major7(0, id: 'mi_1'), // Cmaj7 (I)
          ChordSpec.major7(8, id: 'mi_2'), // Abmaj7 (bVI from Aeolian)
          ChordSpec.dominant7(10, id: 'mi_3'), // Bb7 (bVII7 from Mixolydian/Aeolian)
          ChordSpec.minor7(5, id: 'mi_4'), // Fm7 (iv7 from Aeolian)
          ChordSpec.dominant7(7, id: 'mi_5'), // G7 (V7)
          ChordSpec.major7(0, id: 'mi_6'), // Cmaj7 (I)
        ];
      case 'Diminished Passing':
        return <ChordSpec>[
          ChordSpec.major7(5, id: 'dp_1'), // Fmaj7 (I)
          ChordSpec.dim7(6, id: 'dp_2'), // F#dim7 (#i°7 / vii°7/ii)
          ChordSpec.minor7(7, id: 'dp_3'), // Gm7 (ii7)
          ChordSpec.dim7(8, id: 'dp_4'), // G#dim7 (#ii°7 / vii°7/iii)
          ChordSpec.minor7(9, id: 'dp_5'), // Am7 (iii7)
          ChordSpec.dominant7(2, id: 'dp_6'), // D7 (V7/V)
          ChordSpec.minor7(7, id: 'dp_7', extensions: const {ChordExtension.ninth}), // Gm9
          ChordSpec.dominant7(0, id: 'dp_8', extensions: const {ChordExtension.thirteenth}), // C13
        ];
      case 'Neo-Soul Extended':
        return <ChordSpec>[
          ChordSpec.minor7(0, id: 'ns_1', extensions: const {ChordExtension.ninth}), // Cm9
          ChordSpec.minor7(5, id: 'ns_2', extensions: const {ChordExtension.ninth}), // Fm9
          ChordSpec.dominant7(10, id: 'ns_3', extensions: const {ChordExtension.thirteenth}), // Bb13
          ChordSpec.major7(3, id: 'ns_4', extensions: const {ChordExtension.ninth}), // Ebmaj9
          ChordSpec.major7(8, id: 'ns_5'), // Abmaj7
          ChordSpec.halfDim7(2, id: 'ns_6'), // Dm7b5
          ChordSpec.dominant7(
            7,
            id: 'ns_7',
            alterations: const {ChordAlteration.flat9, ChordAlteration.flat13},
          ), // G7(b9,b13)
          ChordSpec.minor7(0, id: 'ns_8', extensions: const {ChordExtension.ninth}), // Cm9
        ];
      case 'Creep / Chromatic Major':
        return <ChordSpec>[
          ChordSpec.major(0, id: 'cr_1'), // C (I)
          ChordSpec.dominant7(4, id: 'cr_2'), // E7 (V7/vi)
          ChordSpec.major(5, id: 'cr_3'), // F (IV)
          ChordSpec.minor(5, id: 'cr_4'), // Fm (iv)
        ];
      case 'Epic Minor Axis':
        return <ChordSpec>[
          ChordSpec.minor(9, id: 'em_1'), // Am (i)
          ChordSpec.major(5, id: 'em_2'), // F (bVI)
          ChordSpec.major(0, id: 'em_3'), // C (bIII)
          ChordSpec.major(7, id: 'em_4'), // G (bVII)
        ];
      case 'Canon / Pachelbel':
        return <ChordSpec>[
          ChordSpec.major(2, id: 'can_1'), // D (I)
          ChordSpec.major(9, id: 'can_2'), // A (V)
          ChordSpec.minor(11, id: 'can_3'), // Bm (vi)
          ChordSpec.minor(6, id: 'can_4'), // F#m (iii)
          ChordSpec.major(7, id: 'can_5'), // G (IV)
          ChordSpec.major(2, id: 'can_6'), // D (I)
          ChordSpec.major(7, id: 'can_7'), // G (IV)
          ChordSpec.major(9, id: 'can_8'), // A (V)
        ];
      case 'City Pop / Backdoor':
        return <ChordSpec>[
          ChordSpec.major7(5, id: 'cp_1'), // Fmaj7 (IVΔ7)
          ChordSpec.minor7(5, id: 'cp_2'), // Fm7 (iv7)
          ChordSpec.dominant7(
            10,
            id: 'cp_3',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // Bb9 (bVII9)
          ChordSpec.major7(
            0,
            id: 'cp_4',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // Cmaj9 (IΔ9)
        ];
      case 'Dorian Funk Vamp':
        return <ChordSpec>[
          ChordSpec.minor7(
            2,
            id: 'dor_1',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // Dm9 (i9)
          ChordSpec.dominant7(
            7,
            id: 'dor_2',
            extensions: const <ChordExtension>{ChordExtension.thirteenth},
          ), // G13 (IV13)
        ];
      case 'Mixolydian Classic Rock':
        return <ChordSpec>[
          ChordSpec.major(7, id: 'mix_1'), // G (I)
          ChordSpec.major(5, id: 'mix_2'), // F (bVII)
          ChordSpec.major(0, id: 'mix_3'), // C (IV)
          ChordSpec.major(7, id: 'mix_4'), // G (I)
        ];
      case 'Lydian Dreamscape':
        return <ChordSpec>[
          ChordSpec.major7(0, id: 'lyd_1'), // Cmaj7 (IΔ7)
          const ChordSpec(
            id: 'lyd_2',
            rootPc: 2,
            triad: TriadQuality.major,
            extensions: <ChordExtension>{ChordExtension.add9},
          ), // D(add9) (II)
          ChordSpec.major7(0, id: 'lyd_3'), // Cmaj7 (IΔ7)
          ChordSpec.minor7(11, id: 'lyd_4'), // Bm7 (vii7)
        ];
      case 'Phrygian Flamenco':
        return <ChordSpec>[
          ChordSpec.minor(4, id: 'phr_1'), // Em (i)
          ChordSpec.major7(5, id: 'phr_2'), // Fmaj7 (bIIΔ7)
          ChordSpec.major(7, id: 'phr_3'), // G (bIII)
          ChordSpec.major7(5, id: 'phr_4'), // Fmaj7 (bIIΔ7)
        ];
      case 'Jazz Blues Turnaround':
        return <ChordSpec>[
          ChordSpec.dominant7(10, id: 'jb_1'), // Bb7 (I7)
          ChordSpec.dominant7(
            3,
            id: 'jb_2',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // Eb9 (IV9)
          ChordSpec.dominant7(10, id: 'jb_3'), // Bb7 (I7)
          ChordSpec.dominant7(7, id: 'jb_4'), // G7 (V7/ii)
          ChordSpec.minor7(0, id: 'jb_5'), // Cm7 (ii7)
          ChordSpec.dominant7(
            5,
            id: 'jb_6',
            extensions: const <ChordExtension>{ChordExtension.thirteenth},
          ), // F13 (V13)
        ];
      case 'Gospel Walk-Up':
        return <ChordSpec>[
          ChordSpec.major(0, id: 'gos_1'), // C (I)
          ChordSpec.major(0, id: 'gos_2').copyWith(manualInversion: 1), // C/E
          ChordSpec.major(5, id: 'gos_3'), // F (IV)
          ChordSpec.dim7(6, id: 'gos_4'), // F#dim7 (#iv°7)
          ChordSpec.major(0, id: 'gos_5').copyWith(manualInversion: 2), // C/G
          ChordSpec.dominant7(9, id: 'gos_6'), // A7 (V7/ii)
          ChordSpec.minor7(2, id: 'gos_7'), // Dm7 (ii7)
          ChordSpec.dominant7(
            7,
            id: 'gos_8',
            extensions: const <ChordExtension>{ChordExtension.thirteenth},
          ), // G13 (V13)
        ];
      case 'Autumn Leaves Cycle':
        return <ChordSpec>[
          ChordSpec.minor7(0, id: 'al_1'), // Cm7 (ii7 in Bb / iv7 in Gm)
          ChordSpec.dominant7(5, id: 'al_2'), // F7 (V7)
          ChordSpec.major7(10, id: 'al_3'), // Bbmaj7 (IΔ7)
          ChordSpec.major7(3, id: 'al_4'), // Ebmaj7 (IVΔ7)
          ChordSpec.halfDim7(9, id: 'al_5'), // Am7b5 (viiø7)
          ChordSpec.dominant7(
            2,
            id: 'al_6',
            alterations: const <ChordAlteration>{ChordAlteration.flat9},
          ), // D7(b9) (V7/vi)
          ChordSpec.minor7(7, id: 'al_7'), // Gm7 (vi7)
        ];
      case 'Cinematic Chromatic Mediant':
        return <ChordSpec>[
          ChordSpec.major7(0, id: 'cm_1'), // Cmaj7 (IΔ7)
          ChordSpec.major7(3, id: 'cm_2'), // Ebmaj7 (bIIIΔ7)
          ChordSpec.major7(8, id: 'cm_3'), // Abmaj7 (bVIΔ7)
          ChordSpec.dominant7(
            7,
            id: 'cm_4',
            alterations: const <ChordAlteration>{ChordAlteration.flat9},
          ), // G7(b9) (V7b9)
        ];
      case 'ii-V-I + Sec Dom':
      default:
        return <ChordSpec>[
          ChordSpec.minor7(
            2,
            id: 'j_1',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // Dm9 (ii9)
          ChordSpec.dominant7(
            7,
            id: 'j_2',
            extensions: const <ChordExtension>{ChordExtension.thirteenth},
          ), // G13 (V13)
          ChordSpec.major7(
            0,
            id: 'j_3',
            extensions: const <ChordExtension>{ChordExtension.ninth},
          ), // Cmaj9 (IΔ7)
          ChordSpec.dominant7(
            9,
            id: 'j_4',
            alterations: const <ChordAlteration>{ChordAlteration.flat9},
          ), // A7(b9) (V7/ii -> loops back to Dm9)
        ];
    }
  }
}

class _ProgressionSnapshot {
  const _ProgressionSnapshot({
    required this.progression,
    required this.selectedChordIndex,
    required this.activePresetName,
    required this.isKeyLocked,
    required this.lockedKeyTonicPc,
    required this.lockedKeyMode,
  });

  final List<ChordSpec> progression;
  final int selectedChordIndex;
  final String? activePresetName;
  final bool isKeyLocked;
  final int lockedKeyTonicPc;
  final ScaleMode lockedKeyMode;
}
