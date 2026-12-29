import 'dart:convert';

import 'package:hive/hive.dart';
import 'package:intl/intl.dart';

import '../analytics/enterprise_effectiveness_scorecard.dart';
import '../resilience/self_healing_resilience_engine.dart';
import '../security/audit_log_service.dart';
import 'executive_governance_export_service.dart';

enum GovernanceAlertSeverity { info, warning, critical }

class GovernanceAlertItem {
  final String code;
  final GovernanceAlertSeverity severity;
  final String title;
  final String detail;

  const GovernanceAlertItem({
    required this.code,
    required this.severity,
    required this.title,
    required this.detail,
  });

  Map<String, dynamic> toMap() => {
    'code': code,
    'severity': severity.name,
    'title': title,
    'detail': detail,
  };
}

class DailyGovernanceDigest {
  final String businessId;
  final String bossName;
  final DateTime generatedAt;
  final EnterpriseEffectivenessSnapshot scorecard;
  final int policyChangesCount;
  final List<GovernanceAlertItem> alerts;

  const DailyGovernanceDigest({
    required this.businessId,
    required this.bossName,
    required this.generatedAt,
    required this.scorecard,
    required this.policyChangesCount,
    required this.alerts,
  });

  int get criticalAlertCount => alerts
      .where((a) => a.severity == GovernanceAlertSeverity.critical)
      .length;

  String toExecutiveText() {
    final s = scorecard;
    final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(generatedAt);
    final buf = StringBuffer()
      ..writeln('TMG Enterprise Daily Governance Report ($dateStr UTC)')
      ..writeln('Business: $businessId • Executive: $bossName')
      ..writeln('')
      ..writeln('Dashboard Opens: ${s.dashboardOpens}')
      ..writeln('')
      ..writeln('Language Adoption (Samples: ${s.totalLanguageSamples}):')
      ..writeln('EN ${s.englishAdoptionPercent}% (${s.englishSamples})')
      ..writeln('AR ${s.arabicAdoptionPercent}% (${s.arabicSamples})')
      ..writeln('SW ${s.swahiliAdoptionPercent}% (${s.swahiliSamples})')
      ..writeln('LG ${s.lugandaAdoptionPercent}% (${s.lugandaSamples})')
      ..writeln('')
      ..writeln(
        'RTL PDF Success: ${s.rtlSuccessRatePercent}% (${s.rtlPdfSamples} samples)',
      )
      ..writeln(
        'Self-Healing Success: ${s.selfHealingSuccessPercent}% (${s.selfHealingRecoveryCount} recoveries)',
      )
      ..writeln('Policy Changes: $policyChangesCount')
      ..writeln('Critical Governance Alerts: $criticalAlertCount');
    if (alerts.isNotEmpty) {
      buf.writeln('');
      buf.writeln('Active Governance Alerts:');
      for (final a in alerts) {
        buf.writeln(
          '- [${a.severity.name.toUpperCase()}] ${a.title}: ${a.detail}',
        );
      }
    }
    return buf.toString().trim();
  }

  Map<String, dynamic> toMap() => {
    'schemaVersion': 'v3.65.0',
    'businessId': businessId,
    'bossName': bossName,
    'generatedAt': generatedAt.toIso8601String(),
    'dashboardOpens': scorecard.dashboardOpens,
    'languageAdoption': {
      'totalSamples': scorecard.totalLanguageSamples,
      'en': {
        'percent': scorecard.englishAdoptionPercent,
        'samples': scorecard.englishSamples,
      },
      'ar': {
        'percent': scorecard.arabicAdoptionPercent,
        'samples': scorecard.arabicSamples,
      },
      'sw': {
        'percent': scorecard.swahiliAdoptionPercent,
        'samples': scorecard.swahiliSamples,
      },
      'lg': {
        'percent': scorecard.lugandaAdoptionPercent,
        'samples': scorecard.lugandaSamples,
      },
    },
    'rtlPdfSuccessPercent': scorecard.rtlSuccessRatePercent,
    'rtlPdfSamples': scorecard.rtlPdfSamples,
    'selfHealingSuccessPercent': scorecard.selfHealingSuccessPercent,
    'selfHealingRecoveries': scorecard.selfHealingRecoveryCount,
    'policyChanges': policyChangesCount,
    'criticalAlerts': criticalAlertCount,
    'alerts': alerts.map((a) => a.toMap()).toList(),
  };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toMap());

  String toCsvString() {
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    final s = scorecard;
    final rows = <List<String>>[
      ['Metric', 'Value', 'Samples'],
      [
        'Dashboard Opens',
        s.dashboardOpens.toString(),
        s.dashboardOpens.toString(),
      ],
      [
        'EN Adoption %',
        '${s.englishAdoptionPercent}%',
        s.englishSamples.toString(),
      ],
      [
        'AR Adoption %',
        '${s.arabicAdoptionPercent}%',
        s.arabicSamples.toString(),
      ],
      [
        'SW Adoption %',
        '${s.swahiliAdoptionPercent}%',
        s.swahiliSamples.toString(),
      ],
      [
        'LG Adoption %',
        '${s.lugandaAdoptionPercent}%',
        s.lugandaSamples.toString(),
      ],
      [
        'RTL PDF Success %',
        '${s.rtlSuccessRatePercent}%',
        s.rtlPdfSamples.toString(),
      ],
      [
        'Self-Healing Success %',
        '${s.selfHealingSuccessPercent}%',
        s.selfHealingRecoveryCount.toString(),
      ],
      [
        'Policy Changes',
        policyChangesCount.toString(),
        policyChangesCount.toString(),
      ],
      [
        'Critical Alerts',
        criticalAlertCount.toString(),
        alerts.length.toString(),
      ],
    ];
    return rows.map((r) => r.map(esc).join(',')).join('\n');
  }
}

/// Phase 9.7 (v3.65.0): Startup Governance Hydration, Daily Digest & Alert Engine
class GovernanceAutomationEngine {
  static const String stateBoxName = 'governance_automation_state';
  static EnterpriseEffectivenessSnapshot? _cachedStartupSnapshot;
  static bool _hydrated = false;

  static bool get isHydrated => _hydrated;
  static EnterpriseEffectivenessSnapshot? get cachedStartupSnapshot =>
      _cachedStartupSnapshot;

  /// Phase 9.7A: Hydrates governance policy, language policy, kill-switch state & scorecard on boot.
  static Future<EnterpriseEffectivenessSnapshot> hydrateOnStartup({
    required String businessId,
    String actorName = 'System Boot',
  }) async {
    final cleanId = businessId.trim().isEmpty
        ? 'default_enterprise'
        : businessId.trim();
    await ExecutiveGovernanceExportService.hydrateLocalPolicy(cleanId);

    try {
      final box = Hive.isBoxOpen(stateBoxName)
          ? Hive.box<String>(stateBoxName)
          : await Hive.openBox<String>(stateBoxName);
      final rawKill = box.get('kill_switch_$cleanId');
      if (rawKill != null) {
        final enabled = rawKill == 'true';
        if (SelfHealingResilienceEngine.isSelfHealingEnabled != enabled) {
          SelfHealingResilienceEngine.setKillSwitch(
            enabled: enabled,
            businessId: cleanId,
            actorName: actorName,
          );
        }
      }
    } catch (_) {}

    final snap = await EnterpriseEffectivenessScorecard.evaluate(cleanId);
    _cachedStartupSnapshot = snap;
    _hydrated = true;
    return snap;
  }

  /// Persists Kill Switch toggle so Startup Hydration restores the exact Boss preference on next boot.
  static Future<void> persistKillSwitchState({
    required String businessId,
    required bool enabled,
  }) async {
    try {
      final box = Hive.isBoxOpen(stateBoxName)
          ? Hive.box<String>(stateBoxName)
          : await Hive.openBox<String>(stateBoxName);
      await box.put('kill_switch_${businessId.trim()}', enabled.toString());
    } catch (_) {}
  }

  /// Phase 9.7C: Evaluates Governance Alert thresholds for Boss action.
  static List<GovernanceAlertItem> evaluateAlerts({
    required EnterpriseEffectivenessSnapshot scorecard,
    required List<AuditLogEntry> auditLogs,
  }) {
    final alerts = <GovernanceAlertItem>[];

    if (scorecard.rtlPdfSamples > 0 && scorecard.rtlSuccessRatePercent < 95.0) {
      alerts.add(
        GovernanceAlertItem(
          code: 'RTL_SUCCESS_BELOW_95',
          severity: GovernanceAlertSeverity.critical,
          title: 'RTL PDF Render Success Below 95%',
          detail:
              'Current RTL PDF success is ${scorecard.rtlSuccessRatePercent}% across ${scorecard.rtlPdfSamples} samples.',
        ),
      );
    }

    if (scorecard.selfHealingRecoveryCount > 0 &&
        scorecard.selfHealingSuccessPercent < 90.0) {
      alerts.add(
        GovernanceAlertItem(
          code: 'SELF_HEAL_BELOW_90',
          severity: GovernanceAlertSeverity.critical,
          title: 'Self-Healing Recovery Rate Below 90%',
          detail:
              'Current recovery success is ${scorecard.selfHealingSuccessPercent}% across ${scorecard.selfHealingRecoveryCount} events.',
        ),
      );
    }
    if (!SelfHealingResilienceEngine.isSelfHealingEnabled) {
      alerts.add(
        const GovernanceAlertItem(
          code: 'SELF_HEALING_PAUSED',
          severity: GovernanceAlertSeverity.warning,
          title: 'Self-Healing Kill Switch Paused',
          detail: 'Autonomous queue/network recovery is currently switched OFF by Boss override.',
        ),
      );
    }
    if (scorecard.dashboardOpens == 0) {
      alerts.add(
        const GovernanceAlertItem(
          code: 'NO_DASHBOARD_ACTIVITY',
          severity: GovernanceAlertSeverity.info,
          title: 'No Boss Dashboard Activity Recorded Yet',
          detail: 'Open Boss Overview & BI to begin accumulating live executive telemetry.',
        ),
      );
    }
    final syncFailures = auditLogs
        .where(
          (e) =>
              e.action == 'LANGUAGE_POLICY_CLOUD_SYNCED' &&
              e.details.contains('cloud=false'),
        )
        .length;
    if (syncFailures > 0) {
      alerts.add(
        GovernanceAlertItem(
          code: 'POLICY_SYNC_PENDING_CLOUD',
          severity: GovernanceAlertSeverity.warning,
          title: 'Language Policy Pending Cloud Sync',
          detail:
              '$syncFailures policy sync(s) saved locally while offline; sync when online.',
        ),
      );
    }
    return alerts;
  }

  /// Phase 9.7B: Generates the Daily Governance Report Digest + Alerts.
  static Future generateDailyDigest({
    required String businessId,
    required String bossName,
  }) async {
    final scorecard = await EnterpriseEffectivenessScorecard.evaluate(
      businessId,
    );
    final logs = await AuditLogService.all(businessId: businessId);
    final policyChanges = logs
        .where(
          (e) =>
              e.action.contains('LANGUAGE_POLICY') ||
              e.action.contains('SELF_HEALING'),
        )
        .length;
    final alerts = evaluateAlerts(scorecard: scorecard, auditLogs: logs);
    return DailyGovernanceDigest(
      businessId: businessId,
      bossName: bossName,
      generatedAt: DateTime.now().toUtc(),
      scorecard: scorecard,
      policyChangesCount: policyChanges,
      alerts: alerts,
    );
  }

  static void resetForTesting() {
    _cachedStartupSnapshot = null;
    _hydrated = false;
  }
}
