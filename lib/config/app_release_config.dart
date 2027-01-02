import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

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

  static String _installedVersion = const String.fromEnvironment(
    'TMG_APP_VERSION',
    defaultValue: '',
  );
  static String _buildNumber = '';
  static String get installedVersion =>
      _installedVersion.isEmpty ? '0.0.0' : _installedVersion;
  static String get buildNumber => _buildNumber;
  static bool get hasInstalledVersion =>
      _installedVersion.isNotEmpty && _installedVersion != '0.0.0';

  /// Semver compare. Null when either side is not a valid x.y.z version,
  /// so callers must fail closed instead of guessing.
  static int? compareVersions(String a, String b) {
    List<int>? parse(String v) {
      final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)').firstMatch(v.trim());
      if (m == null) return null;
      return [
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      ];
    }

    final pa = parse(a);
    final pb = parse(b);
    if (pa == null || pb == null) return null;
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  static bool isNewerVersion(String candidate, String current) =>
      hasInstalledVersion && (compareVersions(candidate, current) ?? 0) > 0;

  @visibleForTesting
  static void setInstalledVersionForTest(String version) =>
      _installedVersion = version;
  static String get versionLabel => _buildNumber.isEmpty
      ? installedVersion
      : '$installedVersion+$_buildNumber';
  static Future<void> init() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) _installedVersion = info.version;
      _buildNumber = info.buildNumber;
    } catch (_) {}
  }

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

/// Single source of truth for TMG brand, domain and legal links.
class TmgBrand {
  static const String appName = 'TMG Business Suite';
  static const String companyName = 'TMG Business Consulting';
  static const String domain = 'tmgbusinessconsulting.com';
  static const String websiteUrl = 'https://tmgbusinessconsulting.com';
  static const String privacyUrl = '$websiteUrl/privacy';
  static const String termsUrl = '$websiteUrl/terms';
  static const String refundUrl = '$websiteUrl/refund-policy';
  static const String supportUrl = '$websiteUrl/support';
  static const String deleteAccountUrl = '$websiteUrl/delete-account';
  static const String supportEmail = 'info@tmgbusinessconsulting.com';
}
