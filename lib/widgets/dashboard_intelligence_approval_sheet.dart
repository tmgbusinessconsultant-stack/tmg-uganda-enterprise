// F1 family: docs/families/F1.md
import 'package:flutter/material.dart';

import '../services/analytics/dashboard_intelligence_engine.dart';

import '../core/theme/app_theme.dart';

class DashboardIntelligenceApprovalSheet extends StatefulWidget {
  final String businessId;
  final String targetRole;
  final String actorName;

  const DashboardIntelligenceApprovalSheet({
    super.key,
    required this.businessId,
    required this.targetRole,
    required this.actorName,
  });

  @override
  State<DashboardIntelligenceApprovalSheet> createState() =>
      _DashboardIntelligenceApprovalSheetState();
}

class _DashboardIntelligenceApprovalSheetState
    extends State<DashboardIntelligenceApprovalSheet> {
  late WorkspaceLayoutState _layoutState;
  late List<LayoutRecommendationProposal> _proposals;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _layoutState = BossLayoutGovernanceStore.getLayout(
      businessId: widget.businessId,
      role: widget.targetRole,
    );
    _proposals =
        LayoutRecommendationEngine.generateProposals(
              currentLayout: _layoutState,
            )
            .where(
              (p) => !BossLayoutGovernanceStore.rejectedProposalIds.contains(
                p.proposalId,
              ),
            )
            .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: TmgColors.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Dashboard Intelligence (${widget.targetRole})',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Switch(
                  value: _layoutState.isLayoutLocked,
                  onChanged: (val) {
                    setState(() {
                      BossLayoutGovernanceStore.setLayoutLocked(
                        businessId: widget.businessId,
                        targetRole: widget.targetRole,
                        locked: val,
                        actorName: widget.actorName,
                      );
                      _refresh();
                    });
                  },
                ),
                Text(_layoutState.isLayoutLocked ? 'Locked' : 'Unlocked'),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.restore, size: 20),
              label: const Text('Restore Default'),
              onPressed: () {
                setState(() {
                  BossLayoutGovernanceStore.restoreDefault(
                    businessId: widget.businessId,
                    targetRole: widget.targetRole,
                    actorName: widget.actorName,
                  );
                  _refresh();
                });
              },
            ),
            const Divider(height: 20),
            if (_layoutState.isLayoutLocked)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Layout is locked by Boss. AI layout proposals are paused until unlocked.',
                ),
              )
            else if (_proposals.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No layout changes recommended right now. Critical Tax, Compliance, Audit, and Approval widgets remain pinned at top.',
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _proposals.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final p = _proposals[index];
                    return Card(
                      elevation: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.widgetTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text('Reason: ${p.rationale.reasonSummary}'),
                            Text(
                              'Revenue Impact: ${p.rationale.revenueImpactLabel} • Search Demand: ${p.rationale.searchDemandLabel}',
                            ),
                            Text(
                              'Role Fit: ${p.rationale.roleAlignmentLabel} • Current: ${p.rationale.currentPositionLabel}',
                            ),
                            Text(
                              'Expected Benefit: ${p.rationale.expectedBenefit}',
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      BossLayoutGovernanceStore.rejectProposal(
                                        proposal: p,
                                        actorName: widget.actorName,
                                      );
                                      _refresh();
                                    });
                                  },
                                  child: const Text('Reject Layout'),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  onPressed: () {
                                    setState(() {
                                      BossLayoutGovernanceStore.acceptProposal(
                                        proposal: p,
                                        actorName: widget.actorName,
                                      );
                                      _refresh();
                                    });
                                  },
                                  child: const Text('Accept Layout'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
