import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tmg_components.dart';
import '../../../services/governance/approval_workflow_engine.dart';
import '../../../services/governance/enterprise_task_approval_engine.dart';

class EnterpriseTasksApprovalsCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final EnterpriseGovernanceActor? actor;

  const EnterpriseTasksApprovalsCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.actor,
  });

  @override
  State<EnterpriseTasksApprovalsCard> createState() =>
      _EnterpriseTasksApprovalsCardState();
}

class _EnterpriseTasksApprovalsCardState
    extends State<EnterpriseTasksApprovalsCard> {
  String? _bannerMsg;
  bool _isErrorBanner = false;
  String _taskFilter = 'ALL'; // ALL | OPEN | ESCALATED | COMPLETED

  /// TMG-052: Configurable Task Assignment Dialog
  void _showAssignTaskDialog() {
    final titleCtrl = TextEditingController();
    final assigneeCtrl = TextEditingController();
    String selectedRole = 'WORKER';
    String selectedPriority = 'HIGH';
    int dueHours = 4;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Assign Enterprise Task'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('task_title_field'),
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Task Title *',
                    hintText: 'e.g. Daily Cold-Chain Audit',
                  ),
                ),
                const SizedBox(height: TmgSpacing.sm),
                TextField(
                  key: const Key('task_assignee_field'),
                  controller: assigneeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assignee Name *',
                    hintText: 'Staff member name',
                  ),
                ),
                const SizedBox(height: TmgSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: const InputDecoration(labelText: 'Assignee Role'),
                  items: const [
                    DropdownMenuItem(value: 'WORKER', child: Text('WORKER')),
                    DropdownMenuItem(
                      value: 'SUPERVISOR',
                      child: Text('SUPERVISOR'),
                    ),
                    DropdownMenuItem(value: 'MANAGER', child: Text('MANAGER')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedRole = v);
                  },
                ),
                const SizedBox(height: TmgSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedPriority,
                        decoration: const InputDecoration(labelText: 'Priority'),
                        items: const [
                          DropdownMenuItem(value: 'HIGH', child: Text('HIGH')),
                          DropdownMenuItem(
                            value: 'MEDIUM',
                            child: Text('MEDIUM'),
                          ),
                          DropdownMenuItem(value: 'LOW', child: Text('LOW')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => selectedPriority = v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: TmgSpacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: dueHours,
                        decoration: const InputDecoration(labelText: 'SLA Window'),
                        items: const [
                          DropdownMenuItem(value: 2, child: Text('2 Hours')),
                          DropdownMenuItem(value: 4, child: Text('4 Hours')),
                          DropdownMenuItem(value: 24, child: Text('24 Hours')),
                          DropdownMenuItem(value: 72, child: Text('3 Days')),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => dueHours = v);
                        },
                      ),
                    ),
                  ],
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: TmgSpacing.sm),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: TmgColors.negative,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm_assign_task_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: TmgColors.primaryNavy,
              ),
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final assignee = assigneeCtrl.text.trim();
                if (title.isEmpty) {
                  setDialogState(() => errorMsg = 'Task title is required.');
                  return;
                }
                if (assignee.isEmpty) {
                  setDialogState(
                    () => errorMsg = 'Assignee name is required.',
                  );
                  return;
                }
                Navigator.pop(dCtx);
                try {
                  final t = await EnterpriseTaskApprovalEngine.assignTask(
                    businessId: widget.businessId,
                    title: title,
                    assigneeName: assignee,
                    assigneeRole: selectedRole,
                    priority: selectedPriority,
                    dueAtUtc: DateTime.now().toUtc().add(
                      Duration(hours: dueHours),
                    ),
                    assignedBy: widget.bossName,
                    actor: widget.actor,
                  );
                  if (!mounted) return;
                  setState(() {
                    _isErrorBanner = false;
                    _bannerMsg = 'Assigned "${t.title}" to ${t.assigneeName}.';
                  });
                } catch (e) {
                  if (!mounted) return;
                  setState(() {
                    _isErrorBanner = true;
                    _bannerMsg = e.toString();
                  });
                }
              },
              child: const Text('Assign Task'),
            ),
          ],
        ),
      ),
    );
  }

  /// TMG-053: Approval Decision Detail & Review Note Dialog
  void _showApprovalDecisionDialog(
    GovernanceApprovalRequest req,
    bool approve,
  ) {
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text('${approve ? "Approve" : "Reject"} Request (${req.id})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(req.title, style: TmgType.title),
            const SizedBox(height: 4),
            Text(
              'Amount: ${req.currencyCode} ${req.amount.toStringAsFixed(0)} • Requested by ${req.requestedBy}',
              style: TmgType.caption,
            ),
            const SizedBox(height: TmgSpacing.sm),
            TextField(
              key: const Key('approval_decision_note_field'),
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Decision Note / Audit Comment',
                hintText: 'Optional rationale recorded in audit log',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_approval_decision_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: approve
                  ? TmgColors.statusGreen
                  : TmgColors.negative,
            ),
            onPressed: () async {
              Navigator.pop(dCtx);
              final ok = await EnterpriseTaskApprovalEngine.decideApproval(
                businessId: widget.businessId,
                requestId: req.id,
                approve: approve,
                decidedBy: widget.bossName,
                note: noteCtrl.text.trim(),
                actor: widget.actor,
              );
              if (!mounted) return;
              setState(() {
                _isErrorBanner = !ok;
                _bannerMsg = ok
                    ? '${approve ? "Approved" : "Rejected"} "${req.title}".'
                    : 'Decision denied: insufficient authority, self-approval, or already decided.';
              });
            },
            child: Text(approve ? 'Confirm Approve' : 'Confirm Reject'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = EnterpriseTaskApprovalEngine.summarize(widget.businessId);
    final allTasks = EnterpriseTaskApprovalEngine.tasksForBusiness(
      widget.businessId,
    );
    final filteredTasks = allTasks.where((t) {
      if (_taskFilter == 'OPEN') {
        return t.status == EnterpriseTaskStatus.open ||
            t.status == EnterpriseTaskStatus.inProgress;
      }
      if (_taskFilter == 'ESCALATED') {
        return t.status == EnterpriseTaskStatus.escalated;
      }
      if (_taskFilter == 'COMPLETED') {
        return t.status == EnterpriseTaskStatus.completed;
      }
      return true;
    }).toList();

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
                  try {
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
                      actor: widget.actor,
                    );
                    if (!mounted) return;
                    setState(() {
                      _isErrorBanner = false;
                      _bannerMsg =
                          'Assigned "${t.title}" to ${t.assigneeName}.';
                    });
                  } catch (e) {
                    if (!mounted) return;
                    setState(() {
                      _isErrorBanner = true;
                      _bannerMsg = e.toString();
                    });
                  }
                },
                icon: const Icon(Icons.add_task, size: 16),
                label: const Text(
                  'Assign Shift Audit Task',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('open_custom_task_dialog_btn'),
                onPressed: _showAssignTaskDialog,
                icon: const Icon(Icons.edit_calendar_outlined, size: 16),
                label: const Text(
                  'Custom Task',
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
                    _isErrorBanner = false;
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
          if (allTasks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final f in const [
                  ('ALL', 'All Tasks'),
                  ('OPEN', 'Open'),
                  ('ESCALATED', 'Escalated'),
                  ('COMPLETED', 'Completed'),
                ])
                  FilterChip(
                    label: Text(f.$2, style: const TextStyle(fontSize: 11)),
                    selected: _taskFilter == f.$1,
                    onSelected: (_) => setState(() => _taskFilter = f.$1),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ...filteredTasks.take(5).map((t) {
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${t.title} • ${t.assigneeName}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isEsc
                                  ? TmgColors.warning
                                  : const Color(0xFF0F294A),
                            ),
                          ),
                          Text(
                            'Priority: ${t.priority} • Due ${DateFormat('dd MMM HH:mm').format(t.dueAtUtc)} UTC',
                            style: TmgType.caption,
                          ),
                        ],
                      ),
                    ),
                    TmgStatusBadge(
                      label: t.status.code,
                      tone: isDone
                          ? TmgBadgeTone.positive
                          : isEsc
                          ? TmgBadgeTone.warning
                          : TmgBadgeTone.info,
                    ),
                    if (!isDone) ...[
                      const SizedBox(width: 6),
                      TextButton(
                        key: ValueKey('complete_task_btn_${t.id}'),
                        onPressed: () async {
                          try {
                            await EnterpriseTaskApprovalEngine.completeTask(
                              businessId: widget.businessId,
                              taskId: t.id,
                              completedBy: widget.bossName,
                              actor: widget.actor,
                            );
                            if (!mounted) return;
                            setState(() {
                              _isErrorBanner = false;
                              _bannerMsg = 'Completed "${t.title}".';
                            });
                          } catch (e) {
                            if (!mounted) return;
                            setState(() {
                              _isErrorBanner = true;
                              _bannerMsg = e.toString();
                            });
                          }
                        },
                        child: const Text(
                          'Complete',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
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
            ...approvals.take(5).map((req) {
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${req.title} (${req.currencyCode} ${req.amount.toStringAsFixed(0)})',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F294A),
                            ),
                          ),
                          Text(
                            'Requested by ${req.requestedBy} • Required: ${req.requiredRole}',
                            style: TmgType.caption,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Review with Audit Note',
                      icon: const Icon(Icons.rate_review_outlined, size: 16),
                      onPressed: () => _showApprovalDecisionDialog(req, true),
                    ),
                    TextButton(
                      key: ValueKey('approve_req_btn_${req.id}'),
                      onPressed: () async {
                        final ok =
                            await EnterpriseTaskApprovalEngine.decideApproval(
                              businessId: widget.businessId,
                              requestId: req.id,
                              approve: true,
                              decidedBy: widget.bossName,
                              actor: widget.actor,
                            );
                        if (!mounted) return;
                        setState(() {
                          _isErrorBanner = !ok;
                          _bannerMsg = ok
                              ? 'Approved "${req.title}".'
                              : 'Decision denied: insufficient authority or already decided.';
                        });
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
                        final ok =
                            await EnterpriseTaskApprovalEngine.decideApproval(
                              businessId: widget.businessId,
                              requestId: req.id,
                              approve: false,
                              decidedBy: widget.bossName,
                              actor: widget.actor,
                            );
                        if (!mounted) return;
                        setState(() {
                          _isErrorBanner = !ok;
                          _bannerMsg = ok
                              ? 'Rejected "${req.title}".'
                              : 'Decision denied: insufficient authority or already decided.';
                        });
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
                color: (_isErrorBanner ? TmgColors.negative : TmgColors.positive)
                    .withValues(alpha: 0.1),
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
