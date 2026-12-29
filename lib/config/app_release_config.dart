import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AppReleaseConfig {
  static const String repoSlug =
      'tmgbusinessconsultant-stack/tmg-enterprise-releases';
  static const String releasesBaseUrl =
      'https://github.com/tmgbusinessconsultant-stack/tmg-enterprise-releases/releases/latest';
  static const String githubLatestApiUrl =
      'https://api.github.com/repos/tmgbusinessconsultant-stack/tmg-enterprise-releases/releases/latest';
  static const String androidApkUrl =
      '$releasesBaseUrl/download/TMG-Enterprise-Android.apk';
  static const String windowsSetupUrl =
      '$releasesBaseUrl/download/TMG-Enterprise-Windows-Setup.exe';
  static const String windowsZipUrl =
      '$releasesBaseUrl/download/TMG-Business-Suite-Windows.zip';

  static const String installedVersion = String.fromEnvironment(
    'TMG_APP_VERSION',
    defaultValue: '5.6.8',
  );

  static String? _cachedLiveInstallerVersion;
  static String? _cachedLiveWebVersion;

  static Future<Map<String, dynamic>?> _fetchWebManifest() async {
    try {
      final res = await http
          .get(
            Uri.parse(
              'version.json?ts=${DateTime.now().millisecondsSinceEpoch}',
            ),
          )
          .timeout(const Duration(milliseconds: 900));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Resolves the latest deployed Web version without falsely prompting native
  /// Android/Windows clients when installers are still on an earlier release.
  static Future<String> resolveLatestWebVersion() async {
    if (_cachedLiveWebVersion != null && _cachedLiveWebVersion!.isNotEmpty) {
      return _cachedLiveWebVersion!;
    }
    if (const bool.fromEnvironment('FLUTTER_TEST')) {
      return installedVersion;
    }
    if (kIsWeb) {
      final manifest = await _fetchWebManifest();
      if (manifest != null) {
        final ver =
            (manifest['webVersion'] ??
                    manifest['latestVersion'] ??
                    manifest['version'] ??
                    '')
                .toString()
                .trim();
        if (ver.isNotEmpty) {
          _cachedLiveWebVersion = ver;
          return ver;
        }
      }
    }
    return installedVersion;
  }

  /// Resolves the latest published native installer release tag from GitHub Releases,
  /// falling back to `latestInstallerVersion` in version.json.
  static Future<String> resolveLatestInstallerVersion() async {
    if (_cachedLiveInstallerVersion != null &&
        _cachedLiveInstallerVersion!.isNotEmpty) {
      return _cachedLiveInstallerVersion!;
    }
    if (const bool.fromEnvironment('FLUTTER_TEST')) {
      return installedVersion;
    }

    try {
      final ghRes = await http
          .get(
            Uri.parse(githubLatestApiUrl),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(milliseconds: 1500));
      if (ghRes.statusCode == 200) {
        final decoded = jsonDecode(ghRes.body);
        if (decoded is Map<String, dynamic>) {
          final rawTag = (decoded['tag_name'] ?? '').toString().trim();
          final cleanVer = rawTag.startsWith('v')
              ? rawTag.substring(1)
              : rawTag;
          if (cleanVer.isNotEmpty) {
            _cachedLiveInstallerVersion = cleanVer;
            return cleanVer;
          }
        }
      }
    } catch (_) {}

    if (kIsWeb) {
      final manifest = await _fetchWebManifest();
      if (manifest != null) {
        final ver =
            (manifest['latestInstallerVersion'] ??
                    manifest['windowsVersion'] ??
                    manifest['androidVersion'] ??
                    '')
                .toString()
                .trim();
        if (ver.isNotEmpty) {
          _cachedLiveInstallerVersion = ver;
          return ver;
        }
      }
    }

    return installedVersion;
  }

  /// Platform-aware release resolver: Web checks Web manifest; native Desktop/Mobile
  /// checks published GitHub Release installers.
  static Future<String> resolveLatestReleaseVersion() {
    if (kIsWeb) {
      return resolveLatestWebVersion();
    }
    return resolveLatestInstallerVersion();
  }
}
