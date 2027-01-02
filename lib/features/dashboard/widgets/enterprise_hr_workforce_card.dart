import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/business_model.dart';
import '../../../services/hr/enterprise_hr_workforce_engine.dart';
import '../../../services/offline/tmg_store.dart';
import '../../../services/security/enterprise_rbac_engine.dart';
import '../../../services/security/enterprise_role_lifecycle_service.dart';

class EnterpriseHrWorkforceCard extends StatefulWidget {
  final String businessId;
  final String bossName;
  final TmgStore? store;
  final String actorRole;

  const EnterpriseHrWorkforceCard({
    super.key,
    required this.businessId,
    required this.bossName,
    this.store,
    this.actorRole = 'HR_MANAGER',
  });

  @override
  State<EnterpriseHrWorkforceCard> createState() =>
      _EnterpriseHrWorkforceCardState();
}

class _EnterpriseHrWorkforceCardState extends State<EnterpriseHrWorkforceCard> {
  String? _statusMsg;
  String? _selectedWorkerId;

  List<WorkerModel> _resolveTenantWorkers() {
    final store = widget.store;
    if (store == null) return const <WorkerModel>[];
    final matchingBiz = store.businesses.where(
      (b) => b.id.trim() == widget.businessId.trim(),
    );
    if (matchingBiz.isEmpty) return const <WorkerModel>[];
    return matchingBiz.first.branches.expand((br) => br.workers).toList();
  }

  @override
  Widget build(BuildContext context) {
    final summary = EnterpriseHrWorkforceEngine.summarize(widget.businessId);
    final pendingLeaves = EnterpriseHrWorkforceEngine.leavesFor(
      widget.businessId,
    ).where((l) => l.status == 'PENDING').toList();

    final workers = _resolveTenantWorkers();
    final activeWorker = workers.isEmpty
        ? null
        : workers.firstWhere(
            (w) => w.id == _selectedWorkerId,
            orElse: () => workers.first,
          );
    final targetWorkerId = activeWorker?.id ?? 'W-STAFF-01';
    final targetWorkerName = activeWorker?.name ?? 'Branch Staff';

    return Container(
      key: const Key('enterprise_hr_workforce_card'),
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
                Icons.badge_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'HR Operations: Staff Directory, Attendance, Leave & Training',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                'Avg Rating: ${summary.averagePerformanceRating}/5.0',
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
              if (workers.isNotEmpty)
                _chip(
                  'Active Staff',
                  workers.length.toString(),
                  TmgColors.primaryNavy,
                ),
              _chip(
                'Shifts',
                summary.attendanceLogsCount.toString(),
                const Color(0xFF0F294A),
              ),
              _chip(
                'Overtime',
                '${summary.totalOvertimeHours}h',
                TmgColors.info,
              ),
              _chip(
                'Pending Leaves',
                summary.pendingLeavesCount.toString(),
                TmgColors.warning,
              ),
              _chip(
                'Trainings',
                summary.certifiedTrainingsCount.toString(),
                const Color(0xFF16A34A),
              ),
            ],
          ),
          if (workers.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('hr_selected_employee_dropdown'),
              isExpanded: true,
              initialValue: activeWorker!.id,
              decoration: const InputDecoration(
                labelText: 'Select Employee for Shift / Training Action',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: workers
                  .map(
                    (w) => DropdownMenuItem(
                      value: w.id,
                      child: Text(
                        '${w.name} (${EnterpriseRole.fromCode(w.role).label})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedWorkerId = v);
              },
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('log_sample_shift_overtime_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F294A),
                  foregroundColor: TmgColors.onBrand,
                ),
                onPressed: () async {
                  final start = DateTime.now().toUtc().subtract(
                    const Duration(hours: 9, minutes: 30),
                  );
                  final att = await EnterpriseHrWorkforceEngine.clockIn(
                    businessId: widget.businessId,
                    branchId: activeWorker?.branchId ?? 'MAIN',
                    workerId: targetWorkerId,
                    workerName: targetWorkerName,
                    atUtc: start,
                  );
                  await EnterpriseHrWorkforceEngine.clockOut(
                    businessId: widget.businessId,
                    attendanceId: att.id,
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Logged 9.5h shift (1.5h Overtime) for $targetWorkerName.';
                  });
                },
                icon: const Icon(Icons.access_time, size: 16),
                label: Text(
                  'Log Shift ($targetWorkerName)',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('certify_staff_training_btn'),
                onPressed: () async {
                  try {
                    await EnterpriseHrWorkforceEngine.recordWorkforceEvent(
                      businessId: widget.businessId,
                      workerId: targetWorkerId,
                      workerName: targetWorkerName,
                      recordType: 'TRAINING_CERT',
                      title: 'SOP & Operational Compliance Certification',
                      ratingOutOfFive: 5.0,
                      actorName: widget.bossName,
                      actorRole: widget.actorRole,
                    );
                    if (!mounted) return;
                    setState(() {
                      _statusMsg =
                          'Recorded Training Certification for $targetWorkerName.';
                    });
                  } on RbacAccessDeniedException catch (e) {
                    if (!mounted) return;
                    setState(() => _statusMsg = e.message);
                  }
                },
                icon: const Icon(Icons.workspace_premium_outlined, size: 16),
                label: const Text(
                  'Certify Staff Training',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          if (workers.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'DEPARTMENT & ROLE ROSTER',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 4),
            ...workers.take(6).map((w) {
              final role = EnterpriseRole.fromCode(w.role);
              final dept =
                  EnterpriseRoleLifecycleService.recordForWorker(
                    businessId: widget.businessId,
                    workerId: w.id,
                  )?.department ??
                  EnterpriseRoleLifecycleService.defaultDepartmentForRole(role);
              return Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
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
                        w.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F294A),
                        ),
                      ),
                    ),
                    Text(
                      '$dept \u2022 ${role.label}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: TmgColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (pendingLeaves.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'PENDING EMPLOYEE LEAVE REQUESTS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 4),
            ...pendingLeaves.take(4).map((lv) {
              return Container(
                key: ValueKey('leave_row_${lv.id}'),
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
                        '${lv.workerName} \u2014 ${lv.leaveType} (${lv.daysRequested}d)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0F294A),
                        ),
                      ),
                    ),
                    TextButton(
                      key: ValueKey('approve_leave_btn_${lv.id}'),
                      onPressed: () async {
                        try {
                          await EnterpriseHrWorkforceEngine.decideLeaveRequest(
                            businessId: widget.businessId,
                            leaveId: lv.id,
                            approve: true,
                            decidedBy: widget.bossName,
                            actorRole: widget.actorRole,
                          );
                          if (!mounted) return;
                          setState(
                            () => _statusMsg =
                                'Approved ${lv.daysRequested}d ${lv.leaveType} leave for ${lv.workerName}.',
                          );
                        } on RbacAccessDeniedException catch (e) {
                          if (!mounted) return;
                          setState(() => _statusMsg = e.message);
                        }
                      },
                      child: const Text(
                        'Approve',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('hr_workforce_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMsg!,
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

  Widget _chip(String label, String val, Color color) {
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
