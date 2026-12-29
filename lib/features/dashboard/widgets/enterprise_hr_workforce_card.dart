import 'package:flutter/material.dart';

import '../../../services/hr/enterprise_hr_workforce_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseHrWorkforceCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseHrWorkforceCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseHrWorkforceCard> createState() =>
      _EnterpriseHrWorkforceCardState();
}

class _EnterpriseHrWorkforceCardState extends State<EnterpriseHrWorkforceCard> {
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final summary = EnterpriseHrWorkforceEngine.summarize(widget.businessId);
    final pendingLeaves = EnterpriseHrWorkforceEngine.leavesFor(
      widget.businessId,
    ).where((l) => l.status == 'PENDING').toList();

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
                  'Advanced HR: Attendance, Overtime, Leave & Performance',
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
                    workerId: 'W-SHIFT-01',
                    workerName: 'Senior Cashier',
                    atUtc: start,
                  );
                  await EnterpriseHrWorkforceEngine.clockOut(
                    businessId: widget.businessId,
                    attendanceId: att.id,
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Logged 9.5h shift (1.5h Overtime) for Senior Cashier.';
                  });
                },
                icon: const Icon(Icons.access_time, size: 16),
                label: const Text(
                  'Log Shift & Overtime',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('certify_staff_training_btn'),
                onPressed: () async {
                  await EnterpriseHrWorkforceEngine.recordWorkforceEvent(
                    businessId: widget.businessId,
                    workerId: 'W-SHIFT-01',
                    workerName: 'Senior Cashier',
                    recordType: 'TRAINING_CERT',
                    title: 'POS PIN Security & Multilingual Receipt SOP',
                    ratingOutOfFive: 5.0,
                  );
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Recorded Staff Compliance Training Certification.';
                  });
                },
                icon: const Icon(Icons.workspace_premium_outlined, size: 16),
                label: const Text(
                  'Certify Staff Training',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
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
                        '${lv.workerName} — ${lv.leaveType} (${lv.daysRequested}d)',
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
                        await EnterpriseHrWorkforceEngine.decideLeaveRequest(
                          businessId: widget.businessId,
                          leaveId: lv.id,
                          approve: true,
                          decidedBy: widget.bossName,
                        );
                        if (!mounted) return;
                        setState(
                          () => _statusMsg =
                              'Approved ${lv.daysRequested}d ${lv.leaveType} leave for ${lv.workerName}.',
                        );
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
