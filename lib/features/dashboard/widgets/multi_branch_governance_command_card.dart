import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/business_model.dart';
import '../../../services/governance/executive_operations_intelligence_engine.dart';
import '../../../services/governance/multi_branch_governance_engine.dart';

class MultiBranchGovernanceCommandCard extends StatefulWidget {
  final String businessId;
  final List<BranchModel> branches;

  const MultiBranchGovernanceCommandCard({
    super.key,
    required this.businessId,
    required this.branches,
  });

  @override
  State<MultiBranchGovernanceCommandCard> createState() =>
      _MultiBranchGovernanceCommandCardState();
}

class _MultiBranchGovernanceCommandCardState
    extends State<MultiBranchGovernanceCommandCard> {
  MultiBranchGovernanceSnapshot? _snapshot;
  ExecutiveOperationsSnapshot? _opsSnapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final snap = await MultiBranchGovernanceEngine.evaluateEnterprise(
      businessId: widget.businessId,
      branches: widget.branches,
    );
    final ops = await ExecutiveOperationsIntelligenceEngine.evaluate(
      businessId: widget.businessId,
      branches: widget.branches,
    );
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _opsSnapshot = ops;
      _isLoading = false;
    });
  }

  Color _cellColor(HeatmapCellStatus status) {
    switch (status) {
      case HeatmapCellStatus.green:
        return const Color(0xFF16A34A);
      case HeatmapCellStatus.amber:
        return TmgColors.warning;
      case HeatmapCellStatus.red:
        return TmgColors.negative;
    }
  }

  Widget _heatDot(HeatmapCellStatus status, String label) {
    final c = _cellColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c),
      ),
    );
  }

  Widget _buildBranchScoreChart(List<dynamic> rankedBranches) {
    if (rankedBranches.isEmpty) return const SizedBox.shrink();
    final visible = rankedBranches.take(6).toList();
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TmgColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BRANCH GOVERNANCE HEALTH COMPARISON (0-100)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: TmgColors.statusGrey,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 115,
            child: BarChart(
              BarChartData(
                barTouchData: const BarTouchData(enabled: false),
                minY: 0,
                maxY: 100,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      interval: 50,
                      getTitlesWidget: (v, _) => Text(
                        '${v.toInt()}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: TmgColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= visible.length) {
                          return const SizedBox.shrink();
                        }
                        final name = visible[i].branchName.toString();
                        final shortName = name.length > 9
                            ? '${name.substring(0, 8)}..'
                            : name;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            shortName,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: TmgColors.brand,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(visible.length, (i) {
                  final score = (visible[i].healthScore as num)
                      .toDouble()
                      .clamp(0.0, 100.0);
                  final barColor = score >= 80
                      ? TmgColors.statusGreen
                      : score >= 60
                      ? TmgColors.accentGold
                      : TmgColors.statusRed;
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: score,
                        color: barColor,
                        width: 20,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = _snapshot;
    final ops = _opsSnapshot;
    return Container(
      key: const Key('multi_branch_command_center_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TmgColors.brand.withValues(alpha: 0.14)),
      ),
      child: _isLoading || snap == null || ops == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_tree_outlined,
                      size: 20,
                      color: TmgColors.brand,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Multi-Branch Command & Operations Intelligence',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: TmgColors.brand,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('refresh_multibranch_ops_btn'),
                      tooltip: 'Refresh Multi-Branch Intelligence',
                      icon: const Icon(
                        Icons.refresh,
                        size: 16,
                        color: TmgColors.brand,
                      ),
                      onPressed: _loadData,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  key: const Key('executive_command_summary_strip'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: TmgColors.brand.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Text(
                        'Enterprise Score: ${ops.enterpriseHealthScore}/100 (${ops.enterpriseBand.label})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TmgColors.brand,
                        ),
                      ),
                      Text(
                        'Top Branch: ${ops.topPerformingBranch}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                      Text(
                        'Momentum: ${ops.fastestImprovingBranch}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: TmgColors.positive,
                        ),
                      ),
                      Text(
                        'Attention: ${ops.attentionBranch}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: TmgColors.warning,
                        ),
                      ),
                    ],
                  ),
                ),
                if (snap.rankedBranches.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _buildBranchScoreChart(snap.rankedBranches),
                ],
                const SizedBox(height: 10),
                const Text(
                  'BRANCH RANKING, BENCHMARKING & 5-PILLAR COMPLIANCE HEATMAP',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.statusGrey,
                  ),
                ),
                const SizedBox(height: 6),
                ...snap.rankedBranches.asMap().entries.map((entry) {
                  final rank = entry.key + 1;
                  final row = entry.value;
                  final bench = ops.benchmarks[entry.key];
                  return Container(
                    key: ValueKey('branch_rank_row_${row.branchId}'),
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: TmgColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '#$rank ${row.branchName} (${row.workerCount} staff)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: TmgColors.brand,
                                ),
                              ),
                            ),
                            Text(
                              '${row.healthScore} ${row.band.label}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          bench.benchmarkLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _heatDot(row.auditStatus, 'Audit'),
                            _heatDot(row.languageStatus, 'Language'),
                            _heatDot(row.syncStatus, 'Sync'),
                            _heatDot(row.recoveryStatus, 'Recovery'),
                            _heatDot(row.rtlStatus, 'RTL'),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 6),
                const Text(
                  'EXECUTIVE ACTION RECOMMENDATIONS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.statusGrey,
                  ),
                ),
                const SizedBox(height: 4),
                ...ops.recommendations
                    .take(4)
                    .map(
                      (rec) => Container(
                        margin: const EdgeInsets.only(bottom: 5),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: TmgColors.infoSurface.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '\u2022 ${rec.branchName} (${rec.governanceScore}): ${rec.recommendation} \u2014 ${rec.reason}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                    ),
                const SizedBox(height: 6),
                const Text(
                  '30-DAY PREDICTIVE RISK FORECAST',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TmgColors.statusGrey,
                  ),
                ),
                const SizedBox(height: 4),
                ...ops.predictiveRisks30d.take(4).map((p) {
                  final probColor = p.probabilityPercent >= 70
                      ? TmgColors.statusRed
                      : p.probabilityPercent >= 40
                      ? TmgColors.warning
                      : TmgColors.statusGreen;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: TmgColors.background,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: probColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '\u2022 [${p.probabilityPercent}% \u2022 ${p.horizonLabel}] ${p.title}: ${p.preventiveAction}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (p.probabilityPercent / 100.0).clamp(
                              0.05,
                              1.0,
                            ),
                            minHeight: 4.5,
                            backgroundColor: TmgColors.border,
                            color: probColor,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
