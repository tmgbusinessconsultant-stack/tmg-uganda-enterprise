import 'package:flutter/material.dart';
import '../../../models/business_model.dart';
import '../../../services/governance/multi_branch_governance_engine.dart';

/// Phase 9.9 (v3.67.0): Multi-Branch Governance Command Center (Ranking + Compliance Heatmap + Risk Register)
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
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      _isLoading = false;
    });
  }

  Color _cellColor(HeatmapCellStatus status) {
    switch (status) {
      case HeatmapCellStatus.green:
        return const Color(0xFF16A34A);
      case HeatmapCellStatus.amber:
        return const Color(0xFFD97706);
      case HeatmapCellStatus.red:
        return const Color(0xFFDC2626);
    }
  }

  Widget _heatDot(HeatmapCellStatus status, String label) {
    final c = _cellColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snap = _snapshot;
    return Container(
      key: const Key('multi_branch_command_center_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF0F294A).withValues(alpha: 0.14)),
      ),
      child: _isLoading || snap == null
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
                    const Icon(Icons.account_tree_outlined, size: 18, color: Color(0xFF0F294A)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Multi-Branch Governance Command Center',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F294A),
                        ),
                      ),
                    ),
                    Text(
                      'Avg Score: ${snap.averageHealthScore}/100',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.teal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'BRANCH HEALTH RANKING & 5-PILLAR COMPLIANCE HEATMAP',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 6),
                ...snap.rankedBranches.asMap().entries.map((entry) {
                  final rank = entry.key + 1;
                  final row = entry.value;
                  return Container(
                    key: ValueKey('branch_rank_row_${row.branchId}'),
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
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
                                  color: Color(0xFF0F294A),
                                ),
                              ),
                            ),
                            Text(
                              '${row.healthScore} ${row.band.label}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ],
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
                  'CROSS-BRANCH GOVERNANCE RISK REGISTER',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 4),
                if (snap.riskRegister.isEmpty)
                  const Text(
                    'All branches compliant — 0 active governance risks.',
                    style: TextStyle(fontSize: 11.5, color: Colors.teal, fontWeight: FontWeight.w600),
                  )
                else
                  ...snap.riskRegister.take(6).map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '• [${r.severity}] ${r.summary}',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155)),
                          ),
                        ),
                      ),
              ],
            ),
    );
  }
}