import 'package:flutter/material.dart';

import '../../../services/governance/enterprise_task_approval_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseTasksApprovalsCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseTasksApprovalsCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseTasksApprovalsCard> createState() =>
      _EnterpriseTasksApprovalsCardState();
}

class _EnterpriseTasksApprovalsCardState
    extends State<EnterpriseTasksApprovalsCard> {
  String? _bannerMsg;

  @override
  Widget build(BuildContext context) {
    final summary = EnterpriseTaskApprovalEngine.summarize(widget.businessId);
    final tasks = EnterpriseTaskApprovalEngine.tasksForBusiness(
      widget.businessId,
    );
    final approvals = EnterpriseTaskApprovalEngine.pendingApprovalsForBusiness(
      widget.businessId,
    );

    return Container(
      key: const Key('enterprise_tasks_approvals_card'),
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
                Icons.task_alt_rounded,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Enterprise Tasks & Manager Approval Queue',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '${summary.openTasksCount + summary.escalatedTasksCount} Active • ${summary.pendingApprovalsCount} Approvals',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _badge(
                'Open Tasks',
                summary.openTasksCount.toString(),
                const Color(0xFF0F294A),
              ),
              _badge(
                'Escalated SLA',
                summary.escalatedTasksCount.toString(),
                TmgColors.warning,
              ),
              _badge(
                'Completed',
                summary.completedTasksCount.toString(),
                const Color(0xFF16A34A),
              ),
              _badge(
                'Pending Approvals',
                summary.pendingApprovalsCount.toString(),
                TmgColors.info,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('assign_quick_compliance_task_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  final t = await EnterpriseTaskApprovalEngine.assignTask(
                    businessId: widget.businessId,
                    title: 'Daily Shift Cash & Stock Count Audit',
                    assigneeName: 'Branch Supervisor',
                    assigneeRole: 'WORKER',
                    priority: 'HIGH',
                    dueAtUtc: DateTime.now().toUtc().add(
                      const Duration(hours: 4),
                    ),
                    assignedBy: widget.bossName,
                  );
                  if (!mounted) return;
                  setState(() {
                    _bannerMsg = 'Assigned "${t.title}" to ${t.assigneeName}.';
                  });
                },
                icon: const Icon(Icons.add_task, size: 16),
                label: const Text(
                  'Assign Shift Audit Task',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('run_sla_escalation_btn'),
                onPressed: () async {
                  final escalated =
                      await EnterpriseTaskApprovalEngine.runSlaEscalationCheck(
                        businessId: widget.businessId,
                      );
                  if (!mounted) return;
                  setState(() {
                    _bannerMsg = escalated.isEmpty
                        ? 'SLA Check complete — 0 overdue tasks.'
                        : 'Auto-escalated ${escalated.length} overdue task(s) to Supervisor/Boss.';
                  });
                },
                icon: const Icon(
                  Icons.notification_important_outlined,
                  size: 16,
                ),
                label: const Text(
                  'Run SLA Escalation Check',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (tasks.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'ASSIGNED & ESCALATED TASKS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 4),
            ...tasks.take(4).map((t) {
              final isEsc = t.status == EnterpriseTaskStatus.escalated;
              final isDone = t.status == EnterpriseTaskStatus.completed;
              return Container(
                key: ValueKey('task_row_${t.id}'),
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isEsc
                        ? TmgColors.warning.withValues(alpha: 0.5)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${t.title} • ${t.assigneeName} [${t.status.code}]',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isEsc
                              ? TmgColors.warning
                              : const Color(0xFF0F294A),
                        ),
                      ),
                    ),
                    if (!isDone)
                      TextButton(
                        key: ValueKey('complete_task_btn_${t.id}'),
                        onPressed: () async {
                          await EnterpriseTaskApprovalEngine.completeTask(
                            businessId: widget.businessId,
                            taskId: t.id,
                            completedBy: widget.bossName,
                          );
                          if (!mounted) return;
                          setState(
                            () => _bannerMsg = 'Completed "${t.title}".',
                          );
                        },
                        child: const Text(
                          'Complete',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
          if (approvals.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'PENDING MANAGER APPROVALS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 4),
            ...approvals.take(4).map((req) {
              return Container(
                key: ValueKey('approval_row_${req.id}'),
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${req.title} (${req.currencyCode} ${req.amount.toStringAsFixed(0)})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F294A),
                        ),
                      ),
                    ),
                    TextButton(
                      key: ValueKey('approve_req_btn_${req.id}'),
                      onPressed: () async {
                        await EnterpriseTaskApprovalEngine.decideApproval(
                          businessId: widget.businessId,
                          requestId: req.id,
                          approve: true,
                          decidedBy: widget.bossName,
                        );
                        if (!mounted) return;
                        setState(() => _bannerMsg = 'Approved "${req.title}".');
                      },
                      child: const Text(
                        'Approve',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                    ),
                    TextButton(
                      key: ValueKey('reject_req_btn_${req.id}'),
                      onPressed: () async {
                        await EnterpriseTaskApprovalEngine.decideApproval(
                          businessId: widget.businessId,
                          requestId: req.id,
                          approve: false,
                          decidedBy: widget.bossName,
                        );
                        if (!mounted) return;
                        setState(() => _bannerMsg = 'Rejected "${req.title}".');
                      },
                      child: const Text(
                        'Reject',
                        style: TextStyle(
                          fontSize: 11,
                          color: TmgColors.negative,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (_bannerMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('tasks_approvals_status_banner'),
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

  Widget _badge(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $val',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
