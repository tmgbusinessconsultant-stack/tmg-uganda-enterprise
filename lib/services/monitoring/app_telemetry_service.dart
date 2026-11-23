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

class AppTelemetryService {
  static final List<TelemetryEventRecord> _events = [];
  static bool _initialized = false;

  static List<TelemetryEventRecord> get recentEvents => List.unmodifiable(_events);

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

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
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
