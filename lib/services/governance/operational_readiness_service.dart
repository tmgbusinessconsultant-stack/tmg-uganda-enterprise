import 'dart:convert';
import 'package:crypto/crypto.dart';

class ControlTask {
  final String id;
  final String tenantId;
  final String framework; // SOC2, ISO27001, QATAR_PDPPL, GDPR
  final String controlCode;
  final String title;
  final String ownerUid;
  final DateTime dueDate;
  final String status; // pending, in_progress, verified
  final List<String> evidenceDocumentIds;
  final String? verifiedBy;
  final DateTime? verifiedAt;

  const ControlTask({
    required this.id,
    required this.tenantId,
    required this.framework,
    required this.controlCode,
    required this.title,
    required this.ownerUid,
    required this.dueDate,
    this.status = 'pending',
    this.evidenceDocumentIds = const [],
    this.verifiedBy,
    this.verifiedAt,
  });

  ControlTask copyWith({
    String? status,
    List<String>? evidenceDocumentIds,
    String? verifiedBy,
    DateTime? verifiedAt,
  }) {
    return ControlTask(
      id: id,
      tenantId: tenantId,
      framework: framework,
      controlCode: controlCode,
      title: title,
      ownerUid: ownerUid,
      dueDate: dueDate,
      status: status ?? this.status,
      evidenceDocumentIds: evidenceDocumentIds ?? this.evidenceDocumentIds,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verifiedAt: verifiedAt ?? this.verifiedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'framework': framework,
        'controlCode': controlCode,
        'title': title,
        'ownerUid': ownerUid,
        'dueDate': dueDate.toIso8601String(),
        'status': status,
        'evidenceDocumentIds': evidenceDocumentIds,
        if (verifiedBy != null) 'verifiedBy': verifiedBy,
        if (verifiedAt != null) 'verifiedAt': verifiedAt!.toIso8601String(),
      };

  factory ControlTask.fromJson(Map<String, dynamic> json) => ControlTask(
        id: json['id'] as String,
        tenantId: json['tenantId'] as String,
        framework: json['framework'] as String,
        controlCode: json['controlCode'] as String,
        title: json['title'] as String,
        ownerUid: json['ownerUid'] as String,
        dueDate: DateTime.parse(json['dueDate'] as String),
        status: (json['status'] as String?) ?? 'pending',
        evidenceDocumentIds:
            (json['evidenceDocumentIds'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList(),
        verifiedBy: json['verifiedBy'] as String?,
        verifiedAt: json['verifiedAt'] != null
            ? DateTime.parse(json['verifiedAt'] as String)
            : null,
      );
}

class ComplianceProgramTracker {
  final Map<String, List<ControlTask>> _tasksByTenant = {};

  ControlTask createTask({
    required String tenantId,
    required String framework,
    required String controlCode,
    required String title,
    required String ownerUid,
    required DateTime dueDate,
  }) {
    final list = _tasksByTenant.putIfAbsent(tenantId, () => []);
    final task = ControlTask(
      id: 'ctrl_${tenantId}_${list.length + 1}',
      tenantId: tenantId,
      framework: framework,
      controlCode: controlCode,
      title: title,
      ownerUid: ownerUid,
      dueDate: dueDate,
    );
    list.add(task);
    return task;
  }

  ControlTask attachEvidence({
    required String tenantId,
    required String taskId,
    required String documentId,
  }) {
    final list = _tasksByTenant[tenantId] ?? [];
    final idx = list.indexWhere((t) => t.id == taskId);
    if (idx == -1) {
      throw StateError('ControlTask not found: $taskId');
    }
    final current = list[idx];
    final updatedEvidence = {...current.evidenceDocumentIds, documentId}.toList();
    final updated = current.copyWith(
      status: current.status == 'pending' ? 'in_progress' : current.status,
      evidenceDocumentIds: updatedEvidence,
    );
    list[idx] = updated;
    return updated;
  }

  ControlTask verifyTask({
    required String tenantId,
    required String taskId,
    required String verifierUid,
    DateTime? at,
  }) {
    final list = _tasksByTenant[tenantId] ?? [];
    final idx = list.indexWhere((t) => t.id == taskId);
    if (idx == -1) {
      throw StateError('ControlTask not found: $taskId');
    }
    final current = list[idx];
    if (current.evidenceDocumentIds.isEmpty) {
      throw StateError('Cannot verify control task without attached evidence.');
    }
    final updated = current.copyWith(
      status: 'verified',
      verifiedBy: verifierUid,
      verifiedAt: at ?? DateTime.now(),
    );
    list[idx] = updated;
    return updated;
  }

  List<ControlTask> tasksForTenant(String tenantId) =>
      List.unmodifiable(_tasksByTenant[tenantId] ?? const []);

  double readinessPercentage(String tenantId) {
    final tasks = _tasksByTenant[tenantId] ?? const [];
    if (tasks.isEmpty) return 0.0;
    final verifiedCount = tasks.where((t) => t.status == 'verified').length;
    return (verifiedCount / tasks.length) * 100.0;
  }
}

class MagicLinkRateLimiter {
  final int maxAttempts;
  final Duration window;
  final Map<String, List<DateTime>> _failuresByKey = {};

  MagicLinkRateLimiter({
    this.maxAttempts = 5,
    this.window = const Duration(minutes: 15),
  });

  bool isBlocked(String key, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    _prune(key, ts);
    return (_failuresByKey[key]?.length ?? 0) >= maxAttempts;
  }

  int recordFailedAttempt(String key, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    _prune(key, ts);
    final list = _failuresByKey.putIfAbsent(key, () => []);
    list.add(ts);
    return list.length;
  }

  void reset(String key) {
    _failuresByKey.remove(key);
  }

  void _prune(String key, DateTime now) {
    final list = _failuresByKey[key];
    if (list == null) return;
    list.removeWhere((t) => now.difference(t) > window);
  }
}

class RuntimeEnvironmentConfig {
  final String environment; // dev, staging, production
  final String apiBaseUrl;
  final String firebaseProjectId;
  final String signingSecret;
  final bool useLocalEmulators;

  const RuntimeEnvironmentConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.firebaseProjectId,
    required this.signingSecret,
    this.useLocalEmulators = false,
  });

  List<String> validate() {
    final errors = <String>[];
    if (!{'dev', 'staging', 'production'}.contains(environment)) {
      errors.add('Invalid environment: $environment');
    }
    if (signingSecret.trim().length < 24) {
      errors.add('Signing secret must be at least 24 characters.');
    }
    if (environment == 'production') {
      if (useLocalEmulators) {
        errors.add('Production cannot enable local emulators.');
      }
      if (apiBaseUrl.contains('localhost') ||
          apiBaseUrl.contains('127.0.0.1') ||
          !apiBaseUrl.startsWith('https://')) {
        errors.add('Production apiBaseUrl must use HTTPS and non-localhost host.');
      }
      if (signingSecret.toLowerCase().contains('dev') ||
          signingSecret.toLowerCase().contains('changeme')) {
        errors.add('Production cannot use placeholder or dev signing secrets.');
      }
    }
    return errors;
  }

  Map<String, dynamic> toRedactedMap() => {
        'environment': environment,
        'apiBaseUrl': apiBaseUrl,
        'firebaseProjectId': firebaseProjectId,
        'useLocalEmulators': useLocalEmulators,
        'signingSecret': '***REDACTED***',
      };
}

class GovernanceTelemetryService {
  final Map<String, List<int>> _latenciesMs = {};
  final Map<String, int> _errorCounts = {};

  void recordLatency(String operation, int milliseconds) {
    _latenciesMs.putIfAbsent(operation, () => []).add(milliseconds);
  }

  void recordError(String subsystem) {
    _errorCounts[subsystem] = (_errorCounts[subsystem] ?? 0) + 1;
  }

  int p95LatencyMs(String operation) {
    final samples = List<int>.from(_latenciesMs[operation] ?? const []);
    if (samples.isEmpty) return 0;
    samples.sort();
    final idx = ((samples.length - 1) * 0.95).round();
    return samples[idx];
  }

  int totalErrors([String? subsystem]) {
    if (subsystem != null) return _errorCounts[subsystem] ?? 0;
    return _errorCounts.values.fold(0, (a, b) => a + b);
  }

  bool isSloHealthy({int maxP95Ms = 500, int maxErrors = 0}) {
    if (totalErrors() > maxErrors) return false;
    for (final op in _latenciesMs.keys) {
      if (p95LatencyMs(op) > maxP95Ms) return false;
    }
    return true;
  }
}

class VerifiedTenantSnapshot {
  final String tenantId;
  final DateTime capturedAt;
  final String payloadJson;
  final String sha256Checksum;

  const VerifiedTenantSnapshot({
    required this.tenantId,
    required this.capturedAt,
    required this.payloadJson,
    required this.sha256Checksum,
  });
}

class DisasterRecoverySnapshotService {
  VerifiedTenantSnapshot createSnapshot({
    required String tenantId,
    required Map<String, dynamic> state,
    DateTime? capturedAt,
  }) {
    final encoded = jsonEncode(state);
    final digest = sha256.convert(utf8.encode(encoded)).toString();
    return VerifiedTenantSnapshot(
      tenantId: tenantId,
      capturedAt: capturedAt ?? DateTime.now(),
      payloadJson: encoded,
      sha256Checksum: digest,
    );
  }

  Map<String, dynamic> verifyAndRestore(VerifiedTenantSnapshot snapshot) {
    final actualDigest =
        sha256.convert(utf8.encode(snapshot.payloadJson)).toString();
    if (actualDigest != snapshot.sha256Checksum) {
      throw StateError('Snapshot checksum mismatch: potential tampering or corruption.');
    }
    return Map<String, dynamic>.from(
      jsonDecode(snapshot.payloadJson) as Map<String, dynamic>,
    );
  }
}

class SecurityRulesDecision {
  final bool allowed;
  final String reason;
  const SecurityRulesDecision({required this.allowed, required this.reason});
}

class SecurityRulesSimulator {
  SecurityRulesDecision evaluateDocumentAccess({
    required String? authUid,
    required String? authTenantId,
    required bool isExternalGuest,
    required Set<String> roles,
    required String resourceTenantId,
    required String operation, // read, write, delete
    required bool legalHoldActive,
    bool hasValidShareGrant = false,
  }) {
    if (authUid == null || authUid.isEmpty) {
      return const SecurityRulesDecision(
        allowed: false,
        reason: 'DENY: Unauthenticated request.',
      );
    }
    if (authTenantId != resourceTenantId) {
      return const SecurityRulesDecision(
        allowed: false,
        reason: 'DENY: Cross-tenant access blocked.',
      );
    }
    if (operation == 'delete') {
      if (legalHoldActive) {
        return const SecurityRulesDecision(
          allowed: false,
          reason: 'DENY: Active legal hold prohibits deletion.',
        );
      }
      if (!roles.contains('administrator') && !roles.contains('compliance_officer')) {
        return const SecurityRulesDecision(
          allowed: false,
          reason: 'DENY: Only administrator or compliance_officer may delete.',
        );
      }
      return const SecurityRulesDecision(
        allowed: true,
        reason: 'ALLOW: Authorized governance deletion.',
      );
    }
    if (isExternalGuest) {
      if (operation == 'read' && hasValidShareGrant) {
        return const SecurityRulesDecision(
          allowed: true,
          reason: 'ALLOW: Scoped external guest read grant valid.',
        );
      }
      return const SecurityRulesDecision(
        allowed: false,
        reason: 'DENY: External guests cannot write or access without active grant.',
      );
    }
    if (operation == 'read') {
      return const SecurityRulesDecision(
        allowed: true,
        reason: 'ALLOW: Tenant member read.',
      );
    }
    if (operation == 'write' &&
        (roles.contains('administrator') ||
            roles.contains('editor') ||
            roles.contains('compliance_officer'))) {
      return const SecurityRulesDecision(
        allowed: true,
        reason: 'ALLOW: Authorized tenant writer.',
      );
    }
    return const SecurityRulesDecision(
      allowed: false,
      reason: 'DENY: Insufficient role permissions for write.',
    );
  }
}
