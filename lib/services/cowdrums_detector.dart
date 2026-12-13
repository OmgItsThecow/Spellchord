import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Detects whether CowDrums (Android `com.cowdrums` or CowDrums Desktop on
/// Windows/Linux) is installed on the current device so Spellchord can unlock
/// integrated CowDrums drum accompaniment.
class CowdrumsDetector {
  CowdrumsDetector._();

  static const MethodChannel _channel =
      MethodChannel('com.sniffingwizard.spellchord/updater');

  static const String androidPackageName = 'com.cowdrums';

  /// Optional test hook to override installation status in unit/widget tests.
  static bool? debugOverrideInstalled;

  static bool get _isTestEnvironment =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Returns true if CowDrums is detected on this device.
  static Future<bool> isInstalled() async {
    if (debugOverrideInstalled != null) {
      return debugOverrideInstalled!;
    }
    if (kIsWeb || _isTestEnvironment) {
      return false;
    }

    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final bool? installed = await _channel.invokeMethod<bool>(
          'isAppInstalled',
          <String, dynamic>{
            'packageName': androidPackageName,
            'urlScheme': 'cowdrums',
          },
        );
        return installed ?? false;
      } catch (_) {
        return false;
      }
    }

    if (Platform.isWindows) {
      return _isWindowsDesktopInstalled();
    }

    if (Platform.isLinux) {
      return _isLinuxDesktopInstalled();
    }

    return false;
  }

  static bool _isWindowsDesktopInstalled() {
    final String sep = Platform.pathSeparator;
    final String? localAppData = Platform.environment['LOCALAPPDATA'];
    final String? programFiles = Platform.environment['PROGRAMFILES'];
    final String? userProfile = Platform.environment['USERPROFILE'];

    final List<String> candidates = <String>[
      if (localAppData != null && localAppData.isNotEmpty)
        '$localAppData${sep}CowDrums Desktop${sep}CowDrums Desktop.exe',
      if (programFiles != null && programFiles.isNotEmpty)
        '$programFiles${sep}CowDrums Desktop${sep}CowDrums Desktop.exe',
      if (userProfile != null && userProfile.isNotEmpty)
        '$userProfile$sep.cowdrums',
    ];

    for (final String path in candidates) {
      if (File(path).existsSync() || Directory(path).existsSync()) {
        return true;
      }
    }
    return false;
  }

  static bool _isLinuxDesktopInstalled() {
    final String? home = Platform.environment['HOME'];
    final List<String> candidates = <String>[
      '/opt/cowdrums-desktop/bin/CowDrums Desktop',
      '/usr/bin/cowdrums-desktop',
      '/usr/local/bin/cowdrums-desktop',
      '/usr/share/applications/cowdrums-desktop.desktop',
      if (home != null && home.isNotEmpty) '$home/.cowdrums',
      if (home != null && home.isNotEmpty)
        '$home/.local/share/applications/cowdrums-desktop.desktop',
    ];

    for (final String path in candidates) {
      if (File(path).existsSync() || Directory(path).existsSync()) {
        return true;
      }
    }
    return false;
  }
}
