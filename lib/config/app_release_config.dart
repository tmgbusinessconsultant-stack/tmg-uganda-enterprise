import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AppReleaseConfig {
  static const String repoSlug =
      'tmgbusinessconsultant-stack/tmg-enterprise-releases';
  static const String releasesBaseUrl = 'https://github.com/tmgbusinessconsultant-stack/tmg-enterprise-releases/releases/latest';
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
    if (!kIsWeb || const bool.fromEnvironment('FLUTTER_TEST')) {
      return installedVersion;
    }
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
    return installedVersion;
  }
}
