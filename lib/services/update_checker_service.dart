import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentBuild,
    required this.latestBuild,
    required this.latestTag,
    required this.downloadUrl,
    required this.releasePageUrl,
    required this.hasUpdate,
  });

  final int currentBuild;
  final int latestBuild;
  final String latestTag;
  final String downloadUrl;
  final String releasePageUrl;
  final bool hasUpdate;
}

class UpdateCheckerService {
  static const int currentBuildNumber = int.fromEnvironment(
    'APP_BUILD_NUMBER',
    defaultValue: 1,
  );

  static const String _latestReleaseApiUrl =
      'https://api.github.com/repos/OmgItsThecow/Spellchord/releases/latest';

  static const MethodChannel _androidChannel = MethodChannel(
    'com.sniffingwizard.spellchord/updater',
  );

  static Future<UpdateCheckResult> checkForUpdates() async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final HttpClientRequest request = await client.getUrl(
        Uri.parse(_latestReleaseApiUrl),
      );
      request.headers.set(HttpHeaders.userAgentHeader, 'Spellchord-App');
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');

      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'GitHub API returned HTTP ${response.statusCode}',
          uri: Uri.parse(_latestReleaseApiUrl),
        );
      }

      final String body = await response.transform(utf8.decoder).join();
      final Map<String, dynamic> json =
          jsonDecode(body) as Map<String, dynamic>;

      final String tagName = (json['tag_name'] as String?) ?? 'v1.0.0';
      final String releasePageUrl =
          (json['html_url'] as String?) ??
          'https://github.com/OmgItsThecow/Spellchord/releases/latest';
      final int latestBuild = parseBuildNumberFromTag(tagName);

      final List<dynamic> assets = (json['assets'] as List<dynamic>?) ?? <dynamic>[];
      final String downloadUrl = _pickPlatformAssetUrl(assets, releasePageUrl);

      return UpdateCheckResult(
        currentBuild: currentBuildNumber,
        latestBuild: latestBuild,
        latestTag: tagName,
        downloadUrl: downloadUrl,
        releasePageUrl: releasePageUrl,
        hasUpdate: latestBuild > currentBuildNumber,
      );
    } finally {
      client.close(force: true);
    }
  }

  static int parseBuildNumberFromTag(String tagName) {
    final RegExpMatch? match = RegExp(r'(\d+)$').firstMatch(tagName.trim());
    if (match == null) return 0;
    return int.tryParse(match.group(1)!) ?? 0;
  }

  static String _pickPlatformAssetUrl(
    List<dynamic> assets,
    String fallbackUrl,
  ) {
    String? expectedName;
    if (!kIsWeb) {
      if (Platform.isWindows) {
        expectedName = 'Spellchord-Setup-x64.exe';
      } else if (Platform.isAndroid) {
        expectedName = 'Spellchord-Android.apk';
      } else if (Platform.isIOS) {
        expectedName = 'Spellchord-iOS-unsigned.ipa';
      } else if (Platform.isLinux) {
        expectedName = 'Spellchord-Linux-x64.tar.gz';
      }
    }

    if (expectedName != null) {
      for (final dynamic item in assets) {
        if (item is Map<String, dynamic>) {
          final String? name = item['name'] as String?;
          final String? url = item['browser_download_url'] as String?;
          if (name == expectedName && url != null && url.isNotEmpty) {
            return url;
          }
        }
      }
    }
    return fallbackUrl;
  }

  static Future<bool> openDownloadUrl(String url) async {
    if (kIsWeb) return false;
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', <String>['/c', 'start', '', url]);
        return true;
      }
      if (Platform.isLinux) {
        await Process.start('xdg-open', <String>[url]);
        return true;
      }
      if (Platform.isAndroid || Platform.isIOS) {
        final bool? opened = await _androidChannel.invokeMethod<bool>(
          'openUrl',
          <String, String>{'url': url},
        );
        return opened ?? false;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static Future<bool> downloadAndInstallUpdate(
    String url, {
    void Function(double? progress)? onProgress,
  }) async {
    if (kIsWeb) return false;
    if (Platform.isIOS) {
      return openDownloadUrl(url);
    }
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'Spellchord-App');
      final HttpClientResponse response = await request.close().timeout(
        const Duration(minutes: 2),
      );
      if (response.statusCode != HttpStatus.ok) {
        return false;
      }

      final String fileName = Platform.isWindows
          ? 'Spellchord-Setup-x64.exe'
          : Platform.isAndroid
              ? 'Spellchord-Android.apk'
              : 'Spellchord-Linux-x64.tar.gz';

      String targetDirPath = Directory.systemTemp.path;
      if (Platform.isAndroid) {
        final String? androidCacheDir = await _androidChannel.invokeMethod<String>(
          'getCacheDir',
        );
        if (androidCacheDir != null && androidCacheDir.isNotEmpty) {
          targetDirPath = androidCacheDir;
        }
      }

      final File targetFile = File(
        '$targetDirPath${Platform.pathSeparator}$fileName',
      );
      if (await targetFile.exists()) {
        await targetFile.delete();
      }

      final IOSink sink = targetFile.openWrite();
      final int totalBytes = response.contentLength;
      int receivedBytes = 0;

      await for (final List<int> chunk in response) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (onProgress != null) {
          onProgress(totalBytes > 0 ? receivedBytes / totalBytes : null);
        }
      }
      await sink.flush();
      await sink.close();

      if (receivedBytes < 100 * 1024) {
        return false;
      }

      if (Platform.isWindows) {
        await Process.start(
          targetFile.path,
          <String>['/SILENT', '/CLOSEAPPLICATIONS', '/RESTARTAPPLICATIONS'],
          mode: ProcessStartMode.detached,
        );
        exit(0);
      }

      if (Platform.isAndroid) {
        final String? status = await _androidChannel.invokeMethod<String>(
          'installApk',
          <String, String>{'path': targetFile.path},
        );
        return status == 'ok' || status == 'needs_permission';
      }

      if (Platform.isLinux) {
        await Process.start('xdg-open', <String>[targetDirPath]);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
