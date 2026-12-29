import 'package:flutter/material.dart';

import '../../../services/governance/enterprise_workflow_automation_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseWorkflowAutomationCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseWorkflowAutomationCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseWorkflowAutomationCard> createState() =>
      _EnterpriseWorkflowAutomationCardState();
}

class _EnterpriseWorkflowAutomationCardState
    extends State<EnterpriseWorkflowAutomationCard> {
  String? _bannerMsg;

  @override
  Widget build(BuildContext context) {
    final executions = EnterpriseWorkflowAutomationEngine.executionsFor(
      widget.businessId,
    );

    return Container(
      key: const Key('enterprise_workflow_automation_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_fix_high_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Cross-Module Workflow Automation Rules',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${executions.length} Runs',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...WorkflowTriggerType.values.map((rule) {
            final enabled = EnterpriseWorkflowAutomationEngine.isRuleEnabled(
              rule,
            );
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rule.label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ),
                  Switch(
                    key: ValueKey('wf_rule_switch_${rule.code}'),
                    value: enabled,
                    onChanged: (val) {
                      setState(() {
                        EnterpriseWorkflowAutomationEngine.setRuleEnabled(
                          rule,
                          val,
                        );
                        _bannerMsg =
                            '${rule.code} automation ${val ? "enabled" : "paused"}.';
                      });
                    },
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('trigger_low_stock_wf_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  final rec =
                      await EnterpriseWorkflowAutomationEngine.triggerLowStock(
                        businessId: widget.businessId,
                        itemName: 'Cold-Chain Insulin Pack',
                        remainingQty: 3,
                        triggeredBy: widget.bossName,
                      );
                  if (!mounted) return;
                  setState(() {
                    _bannerMsg =
                        rec?.summary ??
                        'Low-stock automation rule is currently paused.';
                  });
                },
                icon: const Icon(Icons.bolt, size: 16),
                label: const Text(
                  'Run Low-Stock → Auto-Task',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('trigger_branch_pack_wf_btn'),
                onPressed: () async {
                  final rec =
                      await EnterpriseWorkflowAutomationEngine.triggerNewBranchCompliancePack(
                        businessId: widget.businessId,
                        branchId: 'BR_NEW',
                        branchName: 'Doha Pearl Flagship',
                        bossName: widget.bossName,
                      );
                  if (!mounted) return;
                  setState(() {
                    _bannerMsg =
                        rec?.summary ??
                        'Branch compliance pack rule is currently paused.';
                  });
                },
                icon: const Icon(Icons.library_add_check_outlined, size: 16),
                label: const Text(
                  'Auto-Generate Branch Pack',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (_bannerMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('workflow_automation_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _bannerMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F294A),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
