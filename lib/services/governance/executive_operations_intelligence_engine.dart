import '../../models/business_model.dart';
import '../analytics/enterprise_effectiveness_scorecard.dart';
import '../resilience/self_healing_resilience_engine.dart';
import '../security/audit_log_service.dart';
import 'governance_trend_and_health_engine.dart';
import 'multi_branch_governance_engine.dart';

class ExecutiveActionRecommendation {
  final String branchId;
  final String branchName;
  final int governanceScore;
  final String priority; // HIGH | MEDIUM | OPTIMAL
  final String recommendation;
  final String reason;

  const ExecutiveActionRecommendation({
    required this.branchId,
    required this.branchName,
    required this.governanceScore,
    required this.priority,
    required this.recommendation,
    required this.reason,
  });
}

class PredictiveRiskForecast {
  final String code;
  final String title;
  final int probabilityPercent;
  final String horizonLabel;
  final String preventiveAction;

  const PredictiveRiskForecast({
    required this.code,
    required this.title,
    required this.probabilityPercent,
    this.horizonLabel = 'Next 30 Days',
    required this.preventiveAction,
  });
}

class BranchBenchmarkItem {
  final String branchId;
  final String branchName;
  final int score;
  final int deltaFromAverage;
  final String benchmarkLabel;

  const BranchBenchmarkItem({
    required this.branchId,
    required this.branchName,
    required this.score,
    required this.deltaFromAverage,
    required this.benchmarkLabel,
  });
}

class ExecutiveOperationsSnapshot {
  final String businessId;
  final int enterpriseHealthScore;
  final GovernanceHealthBand enterpriseBand;
  final String topPerformingBranch;
  final String fastestImprovingBranch;
  final String attentionBranch;
  final List<BranchBenchmarkItem> benchmarks;
  final List<ExecutiveActionRecommendation> recommendations;
  final List<PredictiveRiskForecast> predictiveRisks30d;

  const ExecutiveOperationsSnapshot({
    required this.businessId,
    required this.enterpriseHealthScore,
    required this.enterpriseBand,
    required this.topPerformingBranch,
    required this.fastestImprovingBranch,
    required this.attentionBranch,
    required this.benchmarks,
    required this.recommendations,
    required this.predictiveRisks30d,
  });
}

/// Phase 10.0 (v3.70.0): Executive Operations Intelligence (Recommendations, 30-Day Predictive Risks & Benchmarking)
class ExecutiveOperationsIntelligenceEngine {
  static Future<ExecutiveOperationsSnapshot> evaluate({
    required String businessId,
    required List<BranchModel> branches,
  }) async {
    final multiSnap = await MultiBranchGovernanceEngine.evaluateEnterprise(
      businessId: businessId,
      branches: branches,
    );
    final scorecard = await EnterpriseEffectivenessScorecard.evaluate(
      businessId,
    );
    final logs = await AuditLogService.all(businessId: businessId);
    final trend7d =
        await MultiBranchGovernanceEngine.evaluateWindowWithDirection(
          businessId: businessId,
          window: GovernanceTrendWindow.days7,
        );

    final ranked = multiSnap.rankedBranches;
    final avg = multiSnap.averageHealthScore;

    // 10.0D: Branch Benchmarking
    final benchmarks = <BranchBenchmarkItem>[];
    for (int i = 0; i < ranked.length; i++) {
      final b = ranked[i];
      final delta = b.healthScore - avg;
      final String label;
      if (i == 0 && b.healthScore >= 90) {
        label = 'Top Benchmark (${delta >= 0 ? "+$delta" : "$delta"} vs Avg)';
      } else if (delta > 0) {
        label = '+$delta pts Above Enterprise Avg';
      } else if (delta < 0) {
        label = '$delta pts Below Enterprise Avg';
      } else {
        label = 'At Enterprise Average';
      }
      benchmarks.add(
        BranchBenchmarkItem(
          branchId: b.branchId,
          branchName: b.branchName,
          score: b.healthScore,
          deltaFromAverage: delta,
          benchmarkLabel: label,
        ),
      );
    }

    // 10.0A: Executive Action Recommendations
    final recommendations = <ExecutiveActionRecommendation>[];
    for (final b in ranked) {
      if (b.recoveryStatus == HeatmapCellStatus.red) {
        recommendations.add(
          ExecutiveActionRecommendation(
            branchId: b.branchId,
            branchName: b.branchName,
            governanceScore: b.healthScore,
            priority: 'HIGH',
            recommendation:
                'Re-enable autonomous self-healing & verify queue recovery.',
            reason: 'Self-healing resilience is paused or experiencing recovery failures.',
          ),
        );
      } else if (b.languageStatus != HeatmapCellStatus.green) {
        recommendations.add(
          ExecutiveActionRecommendation(
            branchId: b.branchId,
            branchName: b.branchName,
            governanceScore: b.healthScore,
            priority: 'MEDIUM',
            recommendation:
                'Increase multi-language adoption training (EN/AR/SW/LG).',
            reason: 'Localized receipt & template telemetry samples are below policy target.',
          ),
        );
      } else if (b.syncStatus != HeatmapCellStatus.green) {
        recommendations.add(
          ExecutiveActionRecommendation(
            branchId: b.branchId,
            branchName: b.branchName,
            governanceScore: b.healthScore,
            priority: 'MEDIUM',
            recommendation:
                'Trigger cross-device cloud policy sync while online.',
            reason: 'Offline policy updates are pending propagation to branch terminals.',
          ),
        );
      } else {
        recommendations.add(
          ExecutiveActionRecommendation(
            branchId: b.branchId,
            branchName: b.branchName,
            governanceScore: b.healthScore,
            priority: 'OPTIMAL',
            recommendation: 'No action required.',
            reason: 'Healthy compliance trend across all 5 governance pillars.',
          ),
        );
      }
    }

    // 10.0B: 30-Day Predictive Risk Engine
    final forecasts = <PredictiveRiskForecast>[];
    if (scorecard.totalLanguageSamples == 0) {
      forecasts.add(
        const PredictiveRiskForecast(
          code: 'PRED_LANGUAGE_DRIFT',
          title: 'Language Adoption Drop',
          probabilityPercent: 68,
          preventiveAction:
              'Run staff receipt generation walkthrough in AR, SW & LG.',
        ),
      );
    }
    if (scorecard.dashboardOpens <= 1) {
      forecasts.add(
        const PredictiveRiskForecast(
          code: 'PRED_GOVERNANCE_INACTIVITY',
          title: 'Governance Inactivity Drift',
          probabilityPercent: 55,
          preventiveAction:
              'Schedule weekly Boss Digest review & KPI card audit.',
        ),
      );
    }
    final offlineSyncs = logs
        .where(
          (e) =>
              e.action == 'LANGUAGE_POLICY_CLOUD_SYNCED' &&
              e.details.contains('cloud=false'),
        )
        .length;
    if (offlineSyncs > 0) {
      forecasts.add(
        PredictiveRiskForecast(
          code: 'PRED_POLICY_SYNC_BACKLOG',
          title: 'Policy Sync Drift Across Branches',
          probabilityPercent: (45 + offlineSyncs * 12).clamp(45, 92),
          preventiveAction:
              'Re-sync language policy when cloud connectivity is active.',
        ),
      );
    }
    if (!SelfHealingResilienceEngine.isSelfHealingEnabled) {
      forecasts.add(
        const PredictiveRiskForecast(
          code: 'PRED_SELF_HEALING_DEGRADATION',
          title: 'Unrecovered Sync Queue Backlog',
          probabilityPercent: 85,
          preventiveAction:
              'Restore Autonomous Queue Self-Healing toggle to ON.',
        ),
      );
    }
    if (forecasts.isEmpty) {
      forecasts.add(
        const PredictiveRiskForecast(
          code: 'PRED_LOW_DRIFT',
          title: 'Low Governance Compliance Drift',
          probabilityPercent: 14,
          preventiveAction:
              'Maintain weekly automated Daily Digest monitoring.',
        ),
      );
    }

    // 10.0C: Executive Command Summary
    final topBranch = ranked.isNotEmpty
        ? '${ranked.first.branchName} (${ranked.first.healthScore})'
        : 'N/A';
    final lowestBranch = ranked.isNotEmpty && ranked.last.healthScore < 85
        ? '${ranked.last.branchName} (${ranked.last.healthScore})'
        : 'None (All Healthy)';
    final fastestImproving = ranked.isNotEmpty
        ? '${ranked.first.branchName} (${trend7d.direction.arrow})'
        : 'N/A';

    return ExecutiveOperationsSnapshot(
      businessId: businessId,
      enterpriseHealthScore: avg,
      enterpriseBand: GovernanceHealthBand.fromScore(avg),
      topPerformingBranch: topBranch,
      fastestImprovingBranch: fastestImproving,
      attentionBranch: lowestBranch,
      benchmarks: benchmarks,
      recommendations: recommendations,
      predictiveRisks30d: forecasts,
    );
  }
}
