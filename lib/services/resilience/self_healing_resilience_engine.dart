import '../security/audit_log_service.dart';

enum SelfHealingIncidentBucket {
  network('NETWORK'),
  auth('AUTH'),
  cache('CACHE'),
  queue('QUEUE'),
  sync('SYNC');

  final String code;
  const SelfHealingIncidentBucket(this.code);
}

enum SelfHealingActionType {
  retrySync('SELF_HEAL_SYNC_RETRY', SelfHealingIncidentBucket.sync),
  refreshCache('SELF_HEAL_CACHE_REFRESH', SelfHealingIncidentBucket.cache),
  reconnectServices(
    'SELF_HEAL_SERVICES_RECONNECTED',
    SelfHealingIncidentBucket.network,
  ),
  sessionRecovery(
    'SELF_HEAL_SESSION_RECOVERED',
    SelfHealingIncidentBucket.auth,
  ),
  queueRecovery('SELF_HEAL_QUEUE_RECOVERED', SelfHealingIncidentBucket.queue);

  final String auditActionCode;
  final SelfHealingIncidentBucket defaultBucket;
  const SelfHealingActionType(this.auditActionCode, this.defaultBucket);
}

enum ForbiddenMutationDomain {
  financialMutation('FINANCIAL_MUTATION'),
  taxChange('TAX_CHANGE'),
  payrollChange('PAYROLL_CHANGE'),
  invoiceEdit('INVOICE_EDIT'),
  refundDecision('REFUND_DECISION'),
  pricingDecision('PRICING_DECISION'),
  rolePermissionChange('ROLE_PERMISSION_CHANGE'),
  userAccountChange('USER_ACCOUNT_CHANGE');

  final String code;
  const ForbiddenMutationDomain(this.code);
}

class SelfHealingPolicyViolation implements Exception {
  final ForbiddenMutationDomain domain;
  final String reason;
  const SelfHealingPolicyViolation(this.domain, this.reason);
  @override
  String toString() => 'SelfHealingPolicyViolation(${domain.code}): $reason';
}

class SelfHealingSafetyPolicyGate {
  static void assertDomainAllowed({
    required String businessId,
    required ForbiddenMutationDomain? attemptedForbiddenDomain,
    String details = '',
  }) {
    if (attemptedForbiddenDomain != null) {
      AuditLogService.record(
        actorRole: 'SYSTEM',
        actorName: 'SelfHealingSafetyGate',
        businessId: businessId,
        action: 'SELF_HEAL_POLICY_BLOCKED',
        details:
            'Blocked forbidden autonomous mutation ${attemptedForbiddenDomain.code}: $details',
      );
      throw SelfHealingPolicyViolation(
        attemptedForbiddenDomain,
        'Autonomous self-healing is strictly read-only for financial ledgers and governance chains.',
      );
    }
  }
}

class SelfHealingAttemptRecord {
  final String attemptId;
  final String businessId;
  final String incidentKey;
  final SelfHealingIncidentBucket bucket;
  final SelfHealingActionType action;
  final int attemptNumber;
  final bool succeeded;
  final bool escalatedToHuman;
  final String diagnosticNote;
  final DateTime occurredAt;
  const SelfHealingAttemptRecord({
    required this.attemptId,
    required this.businessId,
    required this.incidentKey,
    required this.bucket,
    required this.action,
    required this.attemptNumber,
    required this.succeeded,
    required this.escalatedToHuman,
    required this.diagnosticNote,
    required this.occurredAt,
  });
}

class BucketRecoveryMetrics {
  final SelfHealingIncidentBucket bucket;
  final int attempted;
  final int succeeded;
  final int failed;
  final int escalated;
  const BucketRecoveryMetrics({
    required this.bucket,
    required this.attempted,
    required this.succeeded,
    required this.failed,
    required this.escalated,
  });
  double get successPercent => attempted == 0
      ? 100.0
      : double.parse(((succeeded / attempted) * 100.0).toStringAsFixed(1));
}

class SelfHealingResilienceEngine {
  static const int maxRetriesBeforeCooldown = 3;
  static const Duration cooldownDuration = Duration(minutes: 5);
  static bool _killSwitchEnabled = true;
  static final List<SelfHealingAttemptRecord> _history =
      <SelfHealingAttemptRecord>[];
  static final Map<String, int> _consecutiveFailures = <String, int>{};
  static final Map<String, DateTime> _cooldownUntil = <String, DateTime>{};
  static final Set<String> _completedIdempotencyKeys = <String>{};
  static final List<String> _humanEscalationNotices = <String>[];
  static bool get isSelfHealingEnabled => _killSwitchEnabled;
  static List<SelfHealingAttemptRecord> get history =>
      List.unmodifiable(_history);
  static List<String> get humanEscalationNotices =>
      List.unmodifiable(_humanEscalationNotices);
  static void resetForTesting() {
    _killSwitchEnabled = true;
    _history.clear();
    _consecutiveFailures.clear();
    _cooldownUntil.clear();
    _completedIdempotencyKeys.clear();
    _humanEscalationNotices.clear();
  }

  static void setKillSwitch({
    required bool enabled,
    required String businessId,
    required String actorName,
  }) {
    _killSwitchEnabled = enabled;
    AuditLogService.record(
      actorRole: 'BOSS',
      actorName: actorName,
      businessId: businessId,
      action: enabled ? 'SELF_HEALING_ENABLED' : 'SELF_HEALING_KILL_SWITCH_OFF',
      details: enabled
          ? 'Boss enabled governed autonomous self-healing'
          : 'Boss activated Kill Switch — autonomous self-healing paused',
    );
  }

  static Future<SelfHealingAttemptRecord> executeRecovery({
    required String businessId,
    required String incidentKey,
    required SelfHealingActionType action,
    SelfHealingIncidentBucket? bucketOverride,
    required String idempotencyKey,
    required Future<bool> Function() recoveryOperation,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    final bucket = bucketOverride ?? action.defaultBucket;
    final scopedIncident = '${businessId.trim()}|${incidentKey.trim()}';
    if (!_killSwitchEnabled) {
      final skipped = SelfHealingAttemptRecord(
        attemptId: 'SH-${now.millisecondsSinceEpoch}',
        businessId: businessId,
        incidentKey: incidentKey,
        bucket: bucket,
        action: action,
        attemptNumber: 0,
        succeeded: false,
        escalatedToHuman: false,
        diagnosticNote: 'Skipped: Kill Switch is OFF (passive diagnostic mode)',
        occurredAt: now,
      );
      _history.add(skipped);
      return skipped;
    }
    final scopedIdem = '${businessId.trim()}|${idempotencyKey.trim()}';
    if (_completedIdempotencyKeys.contains(scopedIdem)) {
      final deduped = SelfHealingAttemptRecord(
        attemptId: 'SH-IDEM-${now.millisecondsSinceEpoch}',
        businessId: businessId,
        incidentKey: incidentKey,
        bucket: bucket,
        action: action,
        attemptNumber: 0,
        succeeded: true,
        escalatedToHuman: false,
        diagnosticNote:
            'Idempotent replay suppressed (already recovered: $idempotencyKey)',
        occurredAt: now,
      );
      _history.add(deduped);
      return deduped;
    }
    final activeCooldown = _cooldownUntil[scopedIncident];
    if (activeCooldown != null && now.isBefore(activeCooldown)) {
      final cooled = SelfHealingAttemptRecord(
        attemptId: 'SH-COOL-${now.millisecondsSinceEpoch}',
        businessId: businessId,
        incidentKey: incidentKey,
        bucket: bucket,
        action: action,
        attemptNumber:
            _consecutiveFailures[scopedIncident] ?? maxRetriesBeforeCooldown,
        succeeded: false,
        escalatedToHuman: true,
        diagnosticNote:
            'Circuit breaker cooldown active until ${activeCooldown.toIso8601String()} — human intervention required',
        occurredAt: now,
      );
      _history.add(cooled);
      return cooled;
    }
    final attemptNum = (_consecutiveFailures[scopedIncident] ?? 0) + 1;
    bool ok = false;
    String note = '';
    try {
      ok = await recoveryOperation();
      note = ok
          ? 'Recovery succeeded on attempt #$attemptNum'
          : 'Recovery returned false on attempt #$attemptNum';
    } catch (e) {
      ok = false;
      note = 'Recovery exception on attempt #$attemptNum: $e';
    }
    if (ok) {
      _consecutiveFailures.remove(scopedIncident);
      _cooldownUntil.remove(scopedIncident);
      _completedIdempotencyKeys.add(scopedIdem);
      final rec = SelfHealingAttemptRecord(
        attemptId: 'SH-${now.millisecondsSinceEpoch}-$attemptNum',
        businessId: businessId,
        incidentKey: incidentKey,
        bucket: bucket,
        action: action,
        attemptNumber: attemptNum,
        succeeded: true,
        escalatedToHuman: false,
        diagnosticNote: note,
        occurredAt: now,
      );
      _history.add(rec);
      AuditLogService.record(
        actorRole: 'SYSTEM',
        actorName: 'SelfHealingEngine',
        businessId: businessId,
        action: action.auditActionCode,
        details:
            '[Bucket: ${bucket.code}] $incidentKey recovered on attempt #$attemptNum ($idempotencyKey)',
      );
      return rec;
    }
    _consecutiveFailures[scopedIncident] = attemptNum;
    final shouldEscalate = attemptNum >= maxRetriesBeforeCooldown;
    if (shouldEscalate) {
      _cooldownUntil[scopedIncident] = now.add(cooldownDuration);
      final escalationMsg =
          '[${bucket.code}] Incident "$incidentKey" failed $attemptNum attempts. 5-minute cooldown active; Human Notification escalated to Boss.';
      _humanEscalationNotices.add(escalationMsg);
      AuditLogService.record(
        actorRole: 'SYSTEM',
        actorName: 'SelfHealingEngine',
        businessId: businessId,
        action: 'SELF_HEAL_ESCALATED_TO_HUMAN',
        details: escalationMsg,
      );
    }
    final failedRec = SelfHealingAttemptRecord(
      attemptId: 'SH-${now.millisecondsSinceEpoch}-$attemptNum',
      businessId: businessId,
      incidentKey: incidentKey,
      bucket: bucket,
      action: action,
      attemptNumber: attemptNum,
      succeeded: false,
      escalatedToHuman: shouldEscalate,
      diagnosticNote: note,
      occurredAt: now,
    );
    _history.add(failedRec);
    return failedRec;
  }

  static BucketRecoveryMetrics metricsForBucket({
    required String businessId,
    required SelfHealingIncidentBucket bucket,
  }) {
    final items = _history
        .where(
          (r) =>
              r.businessId == businessId &&
              r.bucket == bucket &&
              r.attemptNumber > 0,
        )
        .toList(growable: false);
    return BucketRecoveryMetrics(
      bucket: bucket,
      attempted: items.length,
      succeeded: items.where((r) => r.succeeded).length,
      failed: items.where((r) => !r.succeeded).length,
      escalated: items.where((r) => r.escalatedToHuman).length,
    );
  }

  static double overallSuccessPercent(String businessId) {
    final items = _history
        .where((r) => r.businessId == businessId && r.attemptNumber > 0)
        .toList(growable: false);
    if (items.isEmpty) return 100.0;
    final ok = items.where((r) => r.succeeded).length;
    return double.parse(((ok / items.length) * 100.0).toStringAsFixed(1));
  }
}
