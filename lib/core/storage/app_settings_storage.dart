import 'dart:convert';
import 'dart:io';

import '../models/chord_spec.dart';

/// Persisted user preferences and last workspace session for CowChord.
class AppSettings {
  const AppSettings({
    this.languageCode,
    this.visualizerMode,
    this.guitarTuningMidi,
    this.guitarStringMask,
    this.leftHandedFretboard,
    this.bpm,
    this.loopPlayback,
    this.drumsEnabled,
    this.cowdrumsGrooveId,
    this.drumVolume,
    this.soundEnabled,
    this.showRomanNumerals,
    this.showScaleOverlay,
    this.showTheoryInspector,
    this.activeImprovScaleIndex,
    this.arpeggioMode,
    this.arpeggioPattern,
    this.lastProgression,
    this.lastActivePresetName,
    this.isKeyLocked,
    this.lockedKeyTonicPc,
    this.lockedKeyMode,
  });

  final String? languageCode;
  final String? visualizerMode;
  final List<int>? guitarTuningMidi;
  final List<bool>? guitarStringMask;
  final bool? leftHandedFretboard;
  final int? bpm;
  final bool? loopPlayback;
  final bool? drumsEnabled;
  final String? cowdrumsGrooveId;
  final double? drumVolume;
  final bool? soundEnabled;
  final bool? showRomanNumerals;
  final bool? showScaleOverlay;
  final bool? showTheoryInspector;
  final int? activeImprovScaleIndex;
  final bool? arpeggioMode;
  final String? arpeggioPattern;
  final List<ChordSpec>? lastProgression;
  final String? lastActivePresetName;
  final bool? isKeyLocked;
  final int? lockedKeyTonicPc;
  final String? lockedKeyMode;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'languageCode': languageCode,
        'visualizerMode': visualizerMode,
        'guitarTuningMidi': guitarTuningMidi,
        'guitarStringMask': guitarStringMask,
        'leftHandedFretboard': leftHandedFretboard,
        'bpm': bpm,
        'loopPlayback': loopPlayback,
        'drumsEnabled': drumsEnabled,
        'cowdrumsGrooveId': cowdrumsGrooveId,
        'drumVolume': drumVolume,
        'soundEnabled': soundEnabled,
        'showRomanNumerals': showRomanNumerals,
        'showScaleOverlay': showScaleOverlay,
        'showTheoryInspector': showTheoryInspector,
        'activeImprovScaleIndex': activeImprovScaleIndex,
        'arpeggioMode': arpeggioMode,
        'arpeggioPattern': arpeggioPattern,
        'lastProgression':
            lastProgression?.map((ChordSpec c) => c.toJson()).toList(),
        'lastActivePresetName': lastActivePresetName,
        'isKeyLocked': isKeyLocked,
        'lockedKeyTonicPc': lockedKeyTonicPc,
        'lockedKeyMode': lockedKeyMode,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    List<int>? parsedTuning;
    if (json['guitarTuningMidi'] is List<dynamic>) {
      final List<int> list = (json['guitarTuningMidi'] as List<dynamic>)
          .whereType<num>()
          .map((num n) => n.toInt().clamp(0, 127))
          .toList();
      if (list.isNotEmpty) {
        parsedTuning = list;
      }
    }

    List<bool>? parsedMask;
    if (json['guitarStringMask'] is List<dynamic>) {
      final List<bool> list = (json['guitarStringMask'] as List<dynamic>)
          .whereType<bool>()
          .toList();
      if (list.isNotEmpty) {
        parsedMask = list;
      }
    }

    List<ChordSpec>? parsedProgression;
    if (json['lastProgression'] is List<dynamic>) {
      final List<ChordSpec> list = <ChordSpec>[];
      for (final dynamic item in json['lastProgression'] as List<dynamic>) {
        if (item is Map<String, dynamic>) {
          list.add(ChordSpec.fromJson(item));
        }
      }
      if (list.isNotEmpty) {
        parsedProgression = list;
      }
    }

    return AppSettings(
      languageCode: json['languageCode']?.toString(),
      visualizerMode: json['visualizerMode']?.toString(),
      guitarTuningMidi: parsedTuning,
      guitarStringMask: parsedMask,
      leftHandedFretboard: json['leftHandedFretboard'] as bool?,
      bpm: (json['bpm'] as num?)?.toInt(),
      loopPlayback: json['loopPlayback'] as bool?,
      drumsEnabled: json['drumsEnabled'] as bool?,
      cowdrumsGrooveId: json['cowdrumsGrooveId']?.toString(),
      drumVolume: (json['drumVolume'] as num?)?.toDouble(),
      soundEnabled: json['soundEnabled'] as bool?,
      showRomanNumerals: json['showRomanNumerals'] as bool?,
      showScaleOverlay: json['showScaleOverlay'] as bool?,
      showTheoryInspector: json['showTheoryInspector'] as bool?,
      activeImprovScaleIndex: (json['activeImprovScaleIndex'] as num?)?.toInt(),
      arpeggioMode: json['arpeggioMode'] as bool?,
      arpeggioPattern: json['arpeggioPattern']?.toString(),
      lastProgression: parsedProgression,
      lastActivePresetName: json['lastActivePresetName']?.toString(),
      isKeyLocked: json['isKeyLocked'] as bool?,
      lockedKeyTonicPc: (json['lockedKeyTonicPc'] as num?)?.toInt(),
      lockedKeyMode: json['lockedKeyMode']?.toString(),
    );
  }
}

/// Pure-Dart JSON storage for CowChord settings and shared data directory paths.
class AppSettingsStorage {
  AppSettingsStorage._();

  static const String appFolder = 'cowchord';
  static const String legacyAppFolder = 'harmonic_explorer';
  static const String _settingsFileName = 'settings.json';

  /// Resolves the platform base data directory without external plugins.
  static String resolveBaseDataDir() {
    if (Platform.isWindows) {
      return Platform.environment['APPDATA'] ??
          Platform.environment['USERPROFILE'] ??
          Directory.systemTemp.path;
    }
    if (Platform.isLinux) {
      final String? xdg = Platform.environment['XDG_DATA_HOME'];
      final String? home = Platform.environment['HOME'];
      if (xdg != null && xdg.isNotEmpty) {
        return xdg;
      }
      if (home != null && home.isNotEmpty) {
        return '$home/.local/share';
      }
      return Directory.systemTemp.path;
    }
    if (Platform.isAndroid) {
      final Directory tempDir = Directory.systemTemp;
      final Directory appDataRoot = tempDir.parent;
      if (appDataRoot.path.isNotEmpty && appDataRoot.path != tempDir.path) {
        return '${appDataRoot.path}${Platform.pathSeparator}files';
      }
      return tempDir.path;
    }
    if (Platform.isIOS) {
      final Directory tempDir = Directory.systemTemp;
      final Directory appContainer = tempDir.parent;
      if (appContainer.path.isNotEmpty && appContainer.path != tempDir.path) {
        return '${appContainer.path}${Platform.pathSeparator}Documents';
      }
      return tempDir.path;
    }
    if (Platform.isMacOS) {
      final String? home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        return '$home/Library/Application Support';
      }
    }
    return Directory.systemTemp.path;
  }

  /// Resolves a file inside the primary `cowchord` app data directory.
  static File resolveDataFile(String fileName, {bool legacy = false}) {
    final String sep = Platform.pathSeparator;
    final String baseDir = resolveBaseDataDir();
    final String folder = legacy ? legacyAppFolder : appFolder;
    return File('$baseDir$sep$folder$sep$fileName');
  }

  /// Loads persisted [AppSettings], returning null if absent or unreadable.
  static Future<AppSettings?> load({File? fileOverride}) async {
    try {
      final File file = fileOverride ?? resolveDataFile(_settingsFileName);
      if (!await file.exists()) {
        return null;
      }
      final String raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return null;
      }
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return AppSettings.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Persists [settings] as formatted JSON.
  static Future<void> save(AppSettings settings, {File? fileOverride}) async {
    try {
      final File file = fileOverride ?? resolveDataFile(_settingsFileName);
      await file.parent.create(recursive: true);
      const JsonEncoder encoder = JsonEncoder.withIndent('  ');
      await file.writeAsString(encoder.convert(settings.toJson()));
    } catch (_) {
      // Gracefully ignore storage failures in restricted sandboxes/tests.
    }
  }
}
