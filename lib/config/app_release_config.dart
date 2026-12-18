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
    defaultValue: '5.6.5',
  );

  static String? _cachedLiveVersion;

  static Future<String> resolveLatestReleaseVersion() async {
    if (_cachedLiveVersion != null && _cachedLiveVersion!.isNotEmpty) {
      return _cachedLiveVersion!;
    }
    if (const bool.fromEnvironment('FLUTTER_TEST')) {
      return installedVersion;
    }

    // 1. Try live GitHub Releases API first so newly published tags appear immediately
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
          final cleanVer = rawTag.startsWith('v') ? rawTag.substring(1) : rawTag;
          if (cleanVer.isNotEmpty) {
            _cachedLiveVersion = cleanVer;
            return cleanVer;
          }
        }
      }
    } catch (_) {}

    // 2. Fallback to hosted web/version.json (cache-busted)
    if (kIsWeb) {
      try {
        final res = await http
            .get(
              Uri.parse(
                'version.json?ts=${DateTime.now().millisecondsSinceEpoch}',
              ),
            )
            .timeout(const Duration(milliseconds: 800));
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          if (decoded is Map<String, dynamic>) {
            final ver = (decoded['latestVersion'] ?? decoded['version'] ?? '')
                .toString()
                .trim();
            if (ver.isNotEmpty) {
              _cachedLiveVersion = ver;
              return ver;
            }
          }
        }
      } catch (_) {}
    }

    return installedVersion;
  }
}