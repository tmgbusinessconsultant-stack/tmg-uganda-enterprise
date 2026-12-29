import 'package:flutter/foundation.dart';

import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';

enum ReleaseChannel {
  production('Production (GA)', 'Stable enterprise release channel'),
  staging('Enterprise Staging', 'Pre-release UAT & board validation'),
  canary('Canary Preview', 'Early-access feature channel');

  final String label;
  final String description;
  const ReleaseChannel(this.label, this.description);
}

class PlatformArtifactSpec {
  final String platform;
  final String format;
  final String outputPath;
  final String buildCommand;
  final bool signedReady;

  const PlatformArtifactSpec({
    required this.platform,
    required this.format,
    required this.outputPath,
    required this.buildCommand,
    this.signedReady = true,
  });
}

class CrashBreadcrumb {
  final DateTime timestamp;
  final String source;
  final String message;

  const CrashBreadcrumb({
    required this.timestamp,
    required this.source,
    required this.message,
  });
}

class ReleasePackagingService {
  static const String semanticVersion = '3.41.0';
  static const int buildNumber = 41;
  static ReleaseChannel activeChannel = ReleaseChannel.production;
  static final List<CrashBreadcrumb> _breadcrumbs = [];

  static List<CrashBreadcrumb> get recentBreadcrumbs =>
      List.unmodifiable(_breadcrumbs);

  static void clearBreadcrumbsForTest() => _breadcrumbs.clear();

  static const List<PlatformArtifactSpec> enterpriseArtifacts = [
    PlatformArtifactSpec(
      platform: 'Web Progressive App',
      format: 'Firebase Hosting Bundle',
      outputPath: 'build/web',
      buildCommand: 'flutter build web --release --no-wasm-dry-run',
    ),
    PlatformArtifactSpec(
      platform: 'Android Direct Enterprise',
      format: 'Signed Release APK',
      outputPath: 'build/app/outputs/flutter-apk/app-release.apk',
      buildCommand: 'flutter build apk --release',
    ),
    PlatformArtifactSpec(
      platform: 'Google Play Store',
      format: 'Android App Bundle (AAB)',
      outputPath: 'build/app/outputs/bundle/release/app-release.aab',
      buildCommand: 'flutter build appbundle --release',
    ),
    PlatformArtifactSpec(
      platform: 'Windows Desktop POS & HQ',
      format: 'Windows x64 Release EXE',
      outputPath: 'build/windows/x64/runner/Release/tmg_app.exe',
      buildCommand: 'flutter build windows --release',
    ),
  ];

  static void installGlobalCrashGuard() {
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      recordCrashBreadcrumb(
        source: 'FlutterError',
        message: details.exceptionAsString(),
      );
      if (prevOnError != null) {
        prevOnError(details);
      }
    };
  }

  static void recordCrashBreadcrumb({
    required String source,
    required String message,
  }) {
    _breadcrumbs.insert(
      0,
      CrashBreadcrumb(
        timestamp: DateTime.now(),
        source: source,
        message: message,
      ),
    );
    if (_breadcrumbs.length > 50) {
      _breadcrumbs.removeLast();
    }
  }

  static Future<void> switchChannel({
    required TmgStore store,
    required ReleaseChannel channel,
  }) async {
    activeChannel = channel;
    final biz = store.activeBusiness;
    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : 'Release Manager',
      businessId: biz.id,
      action: 'RELEASE_CHANNEL_SET: ${channel.label}',
      details: 'Version $semanticVersion+$buildNumber • ${channel.description}',
    );
  }
}
