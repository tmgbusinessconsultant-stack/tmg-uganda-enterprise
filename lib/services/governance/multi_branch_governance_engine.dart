import '../../models/auth_session_context.dart';
import '../../models/business_model.dart';
import 'tenant_governance_repository.dart';
import '../analytics/dashboard_intelligence_engine.dart';
import '../analytics/enterprise_effectiveness_scorecard.dart';
import '../resilience/self_healing_resilience_engine.dart';
import '../security/audit_log_service.dart';
import 'governance_trend_and_health_engine.dart';

enum HeatmapCellStatus {
  green('GREEN'),
  amber('AMBER'),
  red('RED');

  final String code;
  const HeatmapCellStatus(this.code);
}

enum TrendDirection {
  improving('↑', 'Improving'),
  deteriorating('↓', 'Deteriorating'),
  stable('→', 'Stable');

  final String arrow;
  final String label;
  const TrendDirection(this.arrow, this.label);
}

class WindowTrendWithDirection {
  final GovernanceWindowTrend current;
  final TrendDirection direction;
  final int activityDelta;

  const WindowTrendWithDirection({
    required this.current,
    required this.direction,
    required this.activityDelta,
  });

  String get badgeText => '${direction.arrow} ${direction.label}';
}

class BranchGovernanceRisk {
  final String branchId;
  final String branchName;
  final String severity; // CRITICAL | WARNING | INFO
  final String summary;

  const BranchGovernanceRisk({
    required this.branchId,
    required this.branchName,
    required this.severity,
    required this.summary,
  });
}

class BranchGovernanceRankingRow {
  final String branchId;
  final String branchName;
  final int workerCount;
  final int healthScore;
  final GovernanceHealthBand band;
  final HeatmapCellStatus auditStatus;
  final HeatmapCellStatus languageStatus;
  final HeatmapCellStatus syncStatus;
  final HeatmapCellStatus recoveryStatus;
  final HeatmapCellStatus rtlStatus;
  final List<BranchGovernanceRisk> risks;

  const BranchGovernanceRankingRow({
    required this.branchId,
    required this.branchName,
    required this.workerCount,
    required this.healthScore,
    required this.band,
    required this.auditStatus,
    required this.languageStatus,
    required this.syncStatus,
    required this.recoveryStatus,
    required this.rtlStatus,
    required this.risks,
  });
}

class MultiBranchGovernanceSnapshot {
  final String businessId;
  final List<BranchGovernanceRankingRow> rankedBranches;
  final List<BranchGovernanceRisk> riskRegister;
  final int averageHealthScore;

  const MultiBranchGovernanceSnapshot({
    required this.businessId,
    required this.rankedBranches,
    required this.riskRegister,
    required this.averageHealthScore,
  });
}

/// Phase 9.9 (v3.67.0): Multi-Branch Governance Command Center, Compliance Heatmap & Trend Direction Engine
class MultiBranchGovernanceEngine {
  static Future<WindowTrendWithDirection> evaluateWindowWithDirection({
    required String businessId,
    required GovernanceTrendWindow window,
    DateTime? nowOverride,
  }) async {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    final current = await GovernanceTrendAndHealthEngine.evaluateWindow(
      businessId: businessId,
      window: window,
      nowOverride: now,
    );

    final windowDuration = Duration(days: window.days);
    final currentStart = window == GovernanceTrendWindow.today
        ? DateTime.utc(now.year, now.month, now.day)
        : now.subtract(windowDuration);
    final prevStart = currentStart.subtract(windowDuration);

    final logs = await AuditLogService.all(businessId: businessId);
    final prevPolicyChanges = logs
        .where(
          (e) =>
              !e.timestamp.toUtc().isBefore(prevStart) &&
              e.timestamp.toUtc().isBefore(currentStart) &&
              (e.action.contains('LANGUAGE_POLICY') ||
                  e.action.contains('SELF_HEALING') ||
                  e.action.contains('LAYOUT_PROPOSAL')),
        )
        .length;

    final prevOpens =
        DashboardTelemetryEngine.eventsFor(
              businessId: businessId,
              actorRole: 'BOSS',
            )
            .where(
              (e) =>
                  e.type == DashboardEventType.dashboardOpen &&
                  !e.occurredAt.toUtc().isBefore(prevStart) &&
                  e.occurredAt.toUtc().isBefore(currentStart),
            )
            .length;

    final currentSignal = current.dashboardOpens + current.policyChanges;
    final prevSignal = prevOpens + prevPolicyChanges;
    final delta = currentSignal - prevSignal;

    final TrendDirection dir;
    if (current.selfHealingSuccessPercent < 90.0 ||
        current.rtlSuccessPercent < 95.0) {
      dir = TrendDirection.deteriorating;
    } else if (delta > 0) {
      dir = TrendDirection.improving;
    } else if (delta < 0) {
      dir = TrendDirection.deteriorating;
    } else {
      dir = TrendDirection.stable;
    }

    return WindowTrendWithDirection(
      current: current,
      direction: dir,
      activityDelta: delta,
    );
  }

  static Future<MultiBranchGovernanceSnapshot> evaluateEnterprise({
    required String businessId,
    required List<BranchModel> branches,
  }) async {
    final effectiveBranches = branches.isEmpty
        ? <BranchModel>[
            BranchModel(
              id: 'MAIN',
              name: 'Main Branch',
              openTime: '08:00',
              closeTime: '20:00',
              workers: const [],
            ),
          ]
        : branches;

    final scorecard = await EnterpriseEffectivenessScorecard.evaluate(
      businessId,
    );
    final logs = await AuditLogService.all(businessId: businessId);
    final events = DashboardTelemetryEngine.eventsFor(
      businessId: businessId,
      actorRole: 'BOSS',
    );
    final healHistory = SelfHealingResilienceEngine.history
        .where((r) => r.businessId == businessId && r.attemptNumber > 0)
        .toList();

    final failedSyncCount = logs
        .where(
          (e) =>
              e.action == 'LANGUAGE_POLICY_CLOUD_SYNCED' &&
              e.details.contains('cloud=false'),
        )
        .length;

    final rows = <BranchGovernanceRankingRow>[];
    final allRisks = <BranchGovernanceRisk>[];

    for (final b in effectiveBranches) {
      final branchIdNorm = b.id.trim();
      final branchEvents = events
          .where((e) => e.branchId.trim() == branchIdNorm)
          .toList();
      final branchLogs = logs
          .where(
            (e) =>
                e.details.contains(branchIdNorm) ||
                e.details.toLowerCase().contains(b.name.toLowerCase()),
          )
          .toList();
      final branchRisks = <BranchGovernanceRisk>[];

      // 1. Audit column (20 pts)
      final hasAudit =
          branchLogs.isNotEmpty || branchEvents.isNotEmpty || logs.isNotEmpty;
      final auditStatus = (branchLogs.isNotEmpty || branchEvents.isNotEmpty)
          ? HeatmapCellStatus.green
          : hasAudit
          ? HeatmapCellStatus.amber
          : HeatmapCellStatus.red;
      final auditPts = auditStatus == HeatmapCellStatus.green
          ? 20
          : auditStatus == HeatmapCellStatus.amber
          ? 15
          : 8;

      // 2. Language column (20 pts)
      final languageStatus = scorecard.totalLanguageSamples > 0
          ? HeatmapCellStatus.green
          : HeatmapCellStatus.amber;
      final langPts = languageStatus == HeatmapCellStatus.green ? 20 : 12;
      if (scorecard.totalLanguageSamples == 0) {
        branchRisks.add(
          BranchGovernanceRisk(
            branchId: b.id,
            branchName: b.name,
            severity: 'INFO',
            summary: '${b.name}: Low multi-language adoption samples',
          ),
        );
      }

      // 3. Policy Sync column (20 pts)
      final syncStatus = failedSyncCount == 0
          ? HeatmapCellStatus.green
          : HeatmapCellStatus.amber;
      final syncPts = syncStatus == HeatmapCellStatus.green ? 20 : 11;
      if (failedSyncCount > 0) {
        branchRisks.add(
          BranchGovernanceRisk(
            branchId: b.id,
            branchName: b.name,
            severity: 'WARNING',
            summary:
                '${b.name}: Policy sync outdated ($failedSyncCount offline)',
          ),
        );
      }

      // 4. Recovery / Kill Switch column (20 pts)
      final HeatmapCellStatus recoveryStatus;
      final int recoveryPts;
      if (!SelfHealingResilienceEngine.isSelfHealingEnabled) {
        recoveryStatus = HeatmapCellStatus.red;
        recoveryPts = 6;
        branchRisks.add(
          BranchGovernanceRisk(
            branchId: b.id,
            branchName: b.name,
            severity: 'CRITICAL',
            summary: '${b.name}: Kill switch disabled',
          ),
        );
      } else if (scorecard.selfHealingSuccessPercent < 90.0 &&
          healHistory.isNotEmpty) {
        recoveryStatus = HeatmapCellStatus.red;
        recoveryPts = 8;
        branchRisks.add(
          BranchGovernanceRisk(
            branchId: b.id,
            branchName: b.name,
            severity: 'CRITICAL',
            summary:
                '${b.name}: Repeated recovery failures (${scorecard.selfHealingSuccessPercent}%)',
          ),
        );
      } else {
        recoveryStatus = HeatmapCellStatus.green;
        recoveryPts = 20;
      }

      // 5. RTL & Branch Operational Activity column (20 pts)
      final HeatmapCellStatus rtlStatus;
      final int rtlPts;
      if (scorecard.rtlPdfSamples > 0 &&
          scorecard.rtlSuccessRatePercent < 95.0) {
        rtlStatus = HeatmapCellStatus.red;
        rtlPts = 7;
        branchRisks.add(
          BranchGovernanceRisk(
            branchId: b.id,
            branchName: b.name,
            severity: 'CRITICAL',
            summary: '${b.name}: RTL render accuracy below 95%',
          ),
        );
      } else if (branchEvents.isEmpty &&
          b.workers.isEmpty &&
          effectiveBranches.length > 1) {
        rtlStatus = HeatmapCellStatus.amber;
        rtlPts = 14;
        branchRisks.add(
          BranchGovernanceRisk(
            branchId: b.id,
            branchName: b.name,
            severity: 'WARNING',
            summary:
                '${b.name}: Inactive branch telemetry / 0 assigned workers',
          ),
        );
      } else {
        rtlStatus = HeatmapCellStatus.green;
        rtlPts = 20;
      }

      final score = (auditPts + langPts + syncPts + recoveryPts + rtlPts).clamp(
        0,
        100,
      );
      rows.add(
        BranchGovernanceRankingRow(
          branchId: b.id,
          branchName: b.name,
          workerCount: b.workers.length,
          healthScore: score,
          band: GovernanceHealthBand.fromScore(score),
          auditStatus: auditStatus,
          languageStatus: languageStatus,
          syncStatus: syncStatus,
          recoveryStatus: recoveryStatus,
          rtlStatus: rtlStatus,
          risks: branchRisks,
        ),
      );
      allRisks.addAll(branchRisks);
    }
    rows.sort((a, b) => b.healthScore.compareTo(a.healthScore));
    final avg = rows.isEmpty
        ? 0
        : (rows.fold(0, (sum, r) => sum + r.healthScore) / rows.length).round();
    return MultiBranchGovernanceSnapshot(
      businessId: businessId,
      rankedBranches: rows,
      riskRegister: allRisks,
      averageHealthScore: avg,
    );
  }
}

class MultiBranchGovernanceRollup {
  final String tenantId;
  final int branchCount;
  final int activeWorkflowCount;
  final int pendingApprovalCount;
  final int activeShareGrantCount;
  final int collaborationSpaceCount;
  final bool auditChainVerified;

  const MultiBranchGovernanceRollup({
    required this.tenantId,
    required this.branchCount,
    required this.activeWorkflowCount,
    required this.pendingApprovalCount,
    required this.activeShareGrantCount,
    required this.collaborationSpaceCount,
    required this.auditChainVerified,
  });
}

class MultiBranchGovernanceCommandRollup {
  static MultiBranchGovernanceRollup evaluateBranchRollup({
    required BusinessModel business,
    required AuthSessionContext session,
    required TenantGovernanceRepository repository,
  }) {
    final workflows = repository.workflowsForSession(session);
    bool isTerminal(String raw) {
      final s = raw.toLowerCase();
      return s.contains('approved') || s.contains('rejected');
    }

    final pendingApprovals = workflows
        .where((w) => !isTerminal(w.status.toString()))
        .length;
    final grants = repository
        .shareGrantsForSession(session)
        .where((g) => !g.revoked)
        .length;
    final spaces = repository.spacesForSession(session).length;
    final chainOk = repository.verifyAuditChainForSession(session);

    return MultiBranchGovernanceRollup(
      tenantId: session.tenantId,
      branchCount: business.branches.length,
      activeWorkflowCount: workflows.length,
      pendingApprovalCount: pendingApprovals,
      activeShareGrantCount: grants,
      collaborationSpaceCount: spaces,
      auditChainVerified: chainOk,
    );
  }
}
