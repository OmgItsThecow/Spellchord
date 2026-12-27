import 'dart:convert';
import 'dart:io';

import '../models/chord_spec.dart';
import 'app_settings_storage.dart';

/// Persists custom user chord progressions to a local JSON file using only
/// standard `dart:convert` and `dart:io` APIs, with backwards-compatible
/// fallback reading from the legacy `harmonic_explorer` directory.
class PresetStorage {
  PresetStorage._();

  static const String _fileName = 'user_presets.json';

  static File _primaryFile() => AppSettingsStorage.resolveDataFile(_fileName);

  static File _legacyFile() =>
      AppSettingsStorage.resolveDataFile(_fileName, legacy: true);

  /// Loads saved user presets from disk; returns an empty map if none exist.
  static Future<Map<String, List<ChordSpec>>> loadUserPresets({
    File? fileOverride,
    File? legacyFileOverride,
  }) async {
    try {
      final File primary = fileOverride ?? _primaryFile();
      File target = primary;
      if (!await primary.exists()) {
        final File legacy = legacyFileOverride ?? _legacyFile();
        if (await legacy.exists()) {
          target = legacy;
        } else {
          return <String, List<ChordSpec>>{};
        }
      }
      final String raw = await target.readAsString();
      if (raw.trim().isEmpty) {
        return <String, List<ChordSpec>>{};
      }
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, List<ChordSpec>>{};
      }

      final Map<String, List<ChordSpec>> result = <String, List<ChordSpec>>{};
      for (final MapEntry<String, dynamic> entry in decoded.entries) {
        if (entry.value is! List<dynamic>) {
          continue;
        }
        final List<ChordSpec> chords = <ChordSpec>[];
        for (final dynamic item in entry.value as List<dynamic>) {
          if (item is Map<String, dynamic>) {
            chords.add(ChordSpec.fromJson(item));
          }
        }
        if (chords.isNotEmpty) {
          result[entry.key] = chords;
        }
      }
      return result;
    } catch (_) {
      return <String, List<ChordSpec>>{};
    }
  }

  /// Writes all saved user presets to disk as formatted JSON.
  static Future<void> saveUserPresets(
    Map<String, List<ChordSpec>> presets, {
    File? fileOverride,
  }) async {
    try {
      final File file = fileOverride ?? _primaryFile();
      await file.parent.create(recursive: true);
      final Map<String, dynamic> payload = <String, dynamic>{
        for (final MapEntry<String, List<ChordSpec>> entry in presets.entries)
          entry.key:
              entry.value.map((ChordSpec c) => c.toJson()).toList(),
      };
      const JsonEncoder encoder = JsonEncoder.withIndent('  ');
      await file.writeAsString(encoder.convert(payload));
    } catch (_) {
      // Gracefully ignore storage failures in restricted sandboxes/tests.
    }
  }
}
