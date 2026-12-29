import '../analytics/dashboard_intelligence_engine.dart';
import '../analytics/enterprise_effectiveness_scorecard.dart';
import '../resilience/self_healing_resilience_engine.dart';
import '../security/audit_log_service.dart';
import 'governance_automation_engine.dart';

enum GovernanceTrendWindow {
  today('Today', 1),
  days7('7 Days', 7),
  days30('30 Days', 30),
  days90('90 Days', 90);

  final String label;
  final int days;
  const GovernanceTrendWindow(this.label, this.days);
}

enum GovernanceHealthBand {
  critical('Critical'),
  needsAttention('Needs Attention'),
  healthy('Healthy'),
  excellent('Excellent');

  final String label;
  const GovernanceHealthBand(this.label);

  static GovernanceHealthBand fromScore(int score) {
    if (score >= 95) return GovernanceHealthBand.excellent;
    if (score >= 80) return GovernanceHealthBand.healthy;
    if (score >= 60) return GovernanceHealthBand.needsAttention;
    return GovernanceHealthBand.critical;
  }
}

class GovernanceWindowTrend {
  final GovernanceTrendWindow window;
  final int dashboardOpens;
  final int policyChanges;
  final int selfHealingRecoveries;
  final double selfHealingSuccessPercent;
  final double rtlSuccessPercent;
  final int languageSamples;
  final int activeAlertsCount;

  const GovernanceWindowTrend({
    required this.window,
    required this.dashboardOpens,
    required this.policyChanges,
    required this.selfHealingRecoveries,
    required this.selfHealingSuccessPercent,
    required this.rtlSuccessPercent,
    required this.languageSamples,
    required this.activeAlertsCount,
  });

  Map<String, dynamic> toMap() => {
    'window': window.name,
    'label': window.label,
    'days': window.days,
    'dashboardOpens': dashboardOpens,
    'policyChanges': policyChanges,
    'selfHealingRecoveries': selfHealingRecoveries,
    'selfHealingSuccessPercent': selfHealingSuccessPercent,
    'rtlSuccessPercent': rtlSuccessPercent,
    'languageSamples': languageSamples,
    'activeAlertsCount': activeAlertsCount,
  };
}

class GovernanceHealthScore {
  final int totalScore;
  final GovernanceHealthBand band;
  final int governanceActivityPoints; // max 25
  final int selfHealingPoints; // max 25
  final int languageAdoptionPoints; // max 20
  final int auditCompliancePoints; // max 15
  final int policySyncPoints; // max 15
  final List<String> activeRisks;

  const GovernanceHealthScore({
    required this.totalScore,
    required this.band,
    required this.governanceActivityPoints,
    required this.selfHealingPoints,
    required this.languageAdoptionPoints,
    required this.auditCompliancePoints,
    required this.policySyncPoints,
    required this.activeRisks,
  });

  Map<String, dynamic> toMap() => {
    'totalScore': totalScore,
    'band': band.label,
    'breakdown': {
      'governanceActivity25': governanceActivityPoints,
      'selfHealing25': selfHealingPoints,
      'languageAdoption20': languageAdoptionPoints,
      'auditCompliance15': auditCompliancePoints,
      'policySync15': policySyncPoints,
    },
    'activeRisks': activeRisks,
  };
}

/// Phase 9.8 (v3.66.0): 7/30/90-Day Governance Trends, Weighted Health Score & Risk Summary
class GovernanceTrendAndHealthEngine {
  static Future<GovernanceWindowTrend> evaluateWindow({
    required String businessId,
    required GovernanceTrendWindow window,
    DateTime? nowOverride,
  }) async {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    final cutoff = window == GovernanceTrendWindow.today
        ? DateTime.utc(now.year, now.month, now.day)
        : now.subtract(Duration(days: window.days));

    final logs = await AuditLogService.all(businessId: businessId);
    final windowLogs = logs
        .where((e) => !e.timestamp.toUtc().isBefore(cutoff))
        .toList();

    final policyChanges = windowLogs
        .where(
          (e) =>
              e.action.contains('LANGUAGE_POLICY') ||
              e.action.contains('SELF_HEALING') ||
              e.action.contains('LAYOUT_PROPOSAL'),
        )
        .length;

    final openEvents =
        DashboardTelemetryEngine.eventsFor(
              businessId: businessId,
              actorRole: 'BOSS',
            )
            .where(
              (e) =>
                  e.type == DashboardEventType.dashboardOpen &&
                  !e.occurredAt.toUtc().isBefore(cutoff),
            )
            .length;

    final healEvents = SelfHealingResilienceEngine.history
        .where(
          (r) =>
              r.businessId == businessId &&
              r.attemptNumber > 0 &&
              !r.occurredAt.toUtc().isBefore(cutoff),
        )
        .toList();
    final healSucceeded = healEvents.where((r) => r.succeeded).length;
    final healPct = healEvents.isEmpty
        ? 100.0
        : double.parse(
            ((healSucceeded / healEvents.length) * 100.0).toStringAsFixed(1),
          );

    final scorecard = await EnterpriseEffectivenessScorecard.evaluate(
      businessId,
    );
    final alerts = GovernanceAutomationEngine.evaluateAlerts(
      scorecard: scorecard,
      auditLogs: windowLogs,
    );

    return GovernanceWindowTrend(
      window: window,
      dashboardOpens: openEvents,
      policyChanges: policyChanges,
      selfHealingRecoveries: healSucceeded,
      selfHealingSuccessPercent: healPct,
      rtlSuccessPercent: scorecard.rtlSuccessRatePercent,
      languageSamples: scorecard.totalLanguageSamples,
      activeAlertsCount: alerts.length,
    );
  }

  static Future<Map<GovernanceTrendWindow, GovernanceWindowTrend>>
  evaluateAllWindows({
    required String businessId,
    DateTime? nowOverride,
  }) async {
    final out = <GovernanceTrendWindow, GovernanceWindowTrend>{};
    for (final w in GovernanceTrendWindow.values) {
      out[w] = await evaluateWindow(
        businessId: businessId,
        window: w,
        nowOverride: nowOverride,
      );
    }
    return out;
  }

  static Future<GovernanceHealthScore> computeHealthScore({
    required String businessId,
  }) async {
    final scorecard = await EnterpriseEffectivenessScorecard.evaluate(
      businessId,
    );
    final logs = await AuditLogService.all(businessId: businessId);
    final risks = <String>[];

    // 1. Governance Activity (25 pts)
    final activitySignals =
        scorecard.dashboardOpens +
        scorecard.layoutProposalsAccepted +
        scorecard.layoutProposalsRejected;
    final int activityPts = activitySignals >= 5
        ? 25
        : activitySignals >= 2
        ? 20
        : activitySignals == 1
        ? 15
        : 10;
    if (scorecard.dashboardOpens == 0) {
      risks.add('No Boss dashboard activity recorded');
    }

    // 2. Self-Healing Success (25 pts)
    int healPts = 25;
    if (!SelfHealingResilienceEngine.isSelfHealingEnabled) {
      healPts = 10;
      risks.add('Self-Healing Kill Switch disabled');
    } else if (scorecard.selfHealingSuccessPercent < 90.0) {
      healPts = ((scorecard.selfHealingSuccessPercent / 100.0) * 25).round();
      risks.add('Self-Healing recovery rate below 90%');
    }

    // 3. Language Adoption (20 pts)
    final int langPts = scorecard.totalLanguageSamples == 0 ? 12 : 20;
    if (scorecard.totalLanguageSamples == 0) {
      risks.add('Missing multi-language telemetry samples');
    }

    // 4. Audit Compliance & RTL Accuracy (15 pts)
    int auditPts = logs.isNotEmpty ? 15 : 10;
    if (scorecard.rtlPdfSamples > 0 && scorecard.rtlSuccessRatePercent < 95.0) {
      auditPts = 6;
      risks.add('RTL PDF render errors detected (< 95%)');
    }

    // 5. Policy Sync Health (15 pts)
    final failedSyncs = logs
        .where(
          (e) =>
              e.action == 'LANGUAGE_POLICY_CLOUD_SYNCED' &&
              e.details.contains('cloud=false'),
        )
        .length;
    final int syncPts = failedSyncs == 0 ? 15 : 8;
    if (failedSyncs > 0) {
      risks.add('Policy cloud sync pending ($failedSyncs offline save)');
    }

    final total = (activityPts + healPts + langPts + auditPts + syncPts).clamp(
      0,
      100,
    );
    return GovernanceHealthScore(
      totalScore: total,
      band: GovernanceHealthBand.fromScore(total),
      governanceActivityPoints: activityPts,
      selfHealingPoints: healPts,
      languageAdoptionPoints: langPts,
      auditCompliancePoints: auditPts,
      policySyncPoints: syncPts,
      activeRisks: risks,
    );
  }
}
