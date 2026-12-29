import '../../config/app_release_config.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

class AppUpdateStatus {
  final bool updateAvailable;
  final String currentVersion;
  final int currentBuild;
  final String latestVersion;
  final int latestBuild;
  final String releaseNotes;
  final String downloadUrl;
  final bool fromCache;

  const AppUpdateStatus({
    required this.updateAvailable,
    required this.currentVersion,
    required this.currentBuild,
    required this.latestVersion,
    required this.latestBuild,
    this.releaseNotes = '',
    this.downloadUrl = AppReleaseConfig.releasesBaseUrl,
    this.fromCache = false,
  });
}

class UpdateService {
  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.0.0',
  );
  static const int appBuildNumber = int.fromEnvironment(
    'APP_BUILD',
    defaultValue: 1,
  );
  static const String defaultManifestUrl = 'https://githubusercontent.com';
  static const Duration cacheTtl = Duration(hours: 6);

  static AppUpdateStatus? _cachedStatus;
  static DateTime? _lastCheckedAt;

  static void clearCache() {
    _cachedStatus = null;
    _lastCheckedAt = null;
  }

  static bool isNewerRelease({
    required String currentVersion,
    required int currentBuild,
    required String remoteVersion,
    required int remoteBuild,
  }) {
    final cParts = currentVersion
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    final rParts = remoteVersion
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    final len = cParts.length > rParts.length ? cParts.length : rParts.length;
    for (int i = 0; i < len; i++) {
      final c = i < cParts.length ? cParts[i] : 0;
      final r = i < rParts.length ? rParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    return remoteBuild > currentBuild;
  }

  static Future<AppUpdateStatus> checkForUpdates({
    http.Client? client,
    String? manifestUrl,
    String? overrideVersion,
    int? overrideBuild,
    bool forceRefresh = false,
  }) async {
    final curVer = overrideVersion ?? appVersion;
    final curBuild = overrideBuild ?? appBuildNumber;

    if (!forceRefresh &&
        _cachedStatus != null &&
        _lastCheckedAt != null &&
        DateTime.now().difference(_lastCheckedAt!) < cacheTtl) {
      return AppUpdateStatus(
        updateAvailable: _cachedStatus!.updateAvailable,
        currentVersion: curVer,
        currentBuild: curBuild,
        latestVersion: _cachedStatus!.latestVersion,
        latestBuild: _cachedStatus!.latestBuild,
        releaseNotes: _cachedStatus!.releaseNotes,
        downloadUrl: _cachedStatus!.downloadUrl,
        fromCache: true,
      );
    }

    final uri = Uri.parse(manifestUrl ?? defaultManifestUrl);
    final httpClient = client ?? http.Client();
    try {
      final resp = await httpClient
          .get(uri)
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          final latestVer = (decoded['latestVersion'] ?? curVer)
              .toString()
              .trim();
          final latestBuild =
              (decoded['buildNumber'] as num?)?.toInt() ?? curBuild;
          final notes = (decoded['releaseNotes'] ?? '').toString().trim();
          final url =
              (decoded['downloadUrl'] ?? AppReleaseConfig.releasesBaseUrl)
                  .toString()
                  .trim();
          final status = AppUpdateStatus(
            updateAvailable: isNewerRelease(
              currentVersion: curVer,
              currentBuild: curBuild,
              remoteVersion: latestVer,
              remoteBuild: latestBuild,
            ),
            currentVersion: curVer,
            currentBuild: curBuild,
            latestVersion: latestVer,
            latestBuild: latestBuild,
            releaseNotes: notes,
            downloadUrl: url,
          );
          _cachedStatus = status;
          _lastCheckedAt = DateTime.now();
          return status;
        }
      }
    } catch (_) {
      // Offline-first: never throw when offline
    } finally {
      if (client == null) httpClient.close();
    }

    return AppUpdateStatus(
      updateAvailable: false,
      currentVersion: curVer,
      currentBuild: curBuild,
      latestVersion: curVer,
      latestBuild: curBuild,
    );
  }
}
