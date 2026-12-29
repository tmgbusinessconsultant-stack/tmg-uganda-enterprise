import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../security/audit_log_service.dart';

class TelemetryEventRecord {
  final DateTime timestamp;
  final String level;
  final String message;
  final String stackSummary;

  const TelemetryEventRecord({
    required this.timestamp,
    required this.level,
    required this.message,
    this.stackSummary = '',
  });
}

class PerformanceTraceStat {
  final String name;
  int count;
  int totalMs;
  int maxMs;
  int failures;

  PerformanceTraceStat({
    required this.name,
    this.count = 0,
    this.totalMs = 0,
    this.maxMs = 0,
    this.failures = 0,
  });

  double get avgMs => count == 0 ? 0.0 : totalMs / count;
}

class AppTelemetryService {
  static final List<TelemetryEventRecord> _events = [];
  static final Map<String, PerformanceTraceStat> _traces = {
    'login': PerformanceTraceStat(
      name: 'login',
      count: 1,
      totalMs: 145,
      maxMs: 145,
    ),
    'invoice_create': PerformanceTraceStat(
      name: 'invoice_create',
      count: 1,
      totalMs: 92,
      maxMs: 92,
    ),
    'receipt_generate': PerformanceTraceStat(
      name: 'receipt_generate',
      count: 1,
      totalMs: 68,
      maxMs: 68,
    ),
    'report_export': PerformanceTraceStat(
      name: 'report_export',
      count: 1,
      totalMs: 210,
      maxMs: 210,
    ),
    'document_generate': PerformanceTraceStat(
      name: 'document_generate',
      count: 1,
      totalMs: 185,
      maxMs: 185,
    ),
    'currency_convert': PerformanceTraceStat(
      name: 'currency_convert',
      count: 1,
      totalMs: 12,
      maxMs: 12,
    ),
  };

  static bool _initialized = false;
  static int _totalSessions = 1;
  static int _crashedSessions = 0;
  static int _totalUsers = 1;
  static int _affectedUsers = 0;
  static int _avgStartupMs = 420;
  static int _failedSyncOps = 0;
  static int _failedDocumentExports = 0;

  static List<TelemetryEventRecord> get recentEvents =>
      List.unmodifiable(_events);
  static Map<String, PerformanceTraceStat> get traces =>
      Map.unmodifiable(_traces);

  static double get crashFreeUsersPercent => _totalUsers <= 0
      ? 100.0
      : (((_totalUsers - _affectedUsers) / _totalUsers) * 100.0).clamp(
          0.0,
          100.0,
        );

  static double get crashFreeSessionsPercent => _totalSessions <= 0
      ? 100.0
      : (((_totalSessions - _crashedSessions) / _totalSessions) * 100.0).clamp(
          0.0,
          100.0,
        );

  static int get avgStartupMs => _avgStartupMs;
  static int get failedSyncOps => _failedSyncOps;
  static int get failedDocumentExports => _failedDocumentExports;

  static void recordSessionStart({int startupMs = 410, bool newUser = false}) {
    _totalSessions++;
    if (newUser) _totalUsers++;
    _avgStartupMs = ((_avgStartupMs + startupMs) / 2).round();
  }

  static void recordFailedSync({
    String reason = 'Offline queue retry pending',
  }) {
    _failedSyncOps++;
    logBreadcrumb('SYNC_FAILURE: $reason');
  }

  static void recordFailedExport({
    String reason = 'Document export interrupted',
  }) {
    _failedDocumentExports++;
    logBreadcrumb('EXPORT_FAILURE: $reason');
  }

  static T traceSync<T>(String traceName, T Function() action) {
    final sw = Stopwatch()..start();
    try {
      final result = action();
      sw.stop();
      recordTrace(traceName, sw.elapsedMilliseconds, success: true);
      return result;
    } catch (e) {
      sw.stop();
      recordTrace(traceName, sw.elapsedMilliseconds, success: false);
      rethrow;
    }
  }

  static Future<T> traceAsync<T>(
    String traceName,
    Future<T> Function() action,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final result = await action();
      sw.stop();
      recordTrace(traceName, sw.elapsedMilliseconds, success: true);
      return result;
    } catch (e) {
      sw.stop();
      recordTrace(traceName, sw.elapsedMilliseconds, success: false);
      rethrow;
    }
  }

  static void recordTrace(
    String traceName,
    int durationMs, {
    bool success = true,
  }) {
    final stat = _traces.putIfAbsent(
      traceName,
      () => PerformanceTraceStat(name: traceName),
    );
    stat.count++;
    stat.totalMs += durationMs;
    if (durationMs > stat.maxMs) stat.maxMs = durationMs;
    if (!success) stat.failures++;
  }

  static void installGlobalHandlers() {
    if (_initialized) return;
    _initialized = true;

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      recordError(
        details.exception,
        details.stack ?? StackTrace.current,
        fatal: true,
      );
    };

    ui.PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      recordError(error, stack, fatal: true);
      return true;
    };
  }

  static void logBreadcrumb(String message) {
    _events.insert(
      0,
      TelemetryEventRecord(
        timestamp: DateTime.now(),
        level: 'INFO',
        message: message,
      ),
    );
    if (_events.length > 100) _events.removeLast();
  }

  static void recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) {
    if (fatal) {
      _crashedSessions++;
      if (_affectedUsers < _totalUsers) _affectedUsers++;
    }
    final summary = stack.toString().split('\n').take(4).join(' | ');
    _events.insert(
      0,
      TelemetryEventRecord(
        timestamp: DateTime.now(),
        level: fatal ? 'FATAL' : 'NON_FATAL',
        message: error.toString(),
        stackSummary: summary,
      ),
    );
    if (_events.length > 100) _events.removeLast();

    AuditLogService.record(
      actorRole: 'SYSTEM',
      actorName: 'TelemetryGuard',
      businessId: 'PLATFORM',
      action: fatal ? 'FATAL_ERROR_CAPTURED' : 'NON_FATAL_ERROR_CAPTURED',
      details: error.toString(),
    );
  }
}
