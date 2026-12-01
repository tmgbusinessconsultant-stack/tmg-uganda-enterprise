import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_hr_workforce_card.dart';
import 'package:tmg_app/services/hr/enterprise_hr_workforce_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase105_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (e) {
      // Ignore close error on Windows
    }
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (e) {
      // Ignore temp folder lock on Windows
    }
  });
  setUp(() {
    EnterpriseHrWorkforceEngine.resetForTesting();
  });
  group('Phase 10.5 (v3.75.0): Advanced HR & Workforce Suite', () {
    test('1. Tracks Attendance clock-in/out and calculates Overtime hours beyond 8h shift', () async {
      const bizId = 'biz_phase105_att';
      final start = DateTime.utc(2026, 12, 1, 8, 0);
      final end = DateTime.utc(2026, 12, 1, 18, 30); // 10.5 hours -> 2.5h OT
      final entry = await EnterpriseHrWorkforceEngine.clockIn(
        businessId: bizId,
        workerId: 'W-10',
        workerName: 'Fatima Al-Mansoor',
        atUtc: start,
      );
      final out = await EnterpriseHrWorkforceEngine.clockOut(
        businessId: bizId,
        attendanceId: entry.id,
        atUtc: end,
      );
      expect(out!.workedHours, 10.5);
      expect(out.overtimeHours, 2.5);
      expect(EnterpriseHrWorkforceEngine.summarize(bizId).totalOvertimeHours, 2.5);
    });
    test('2. Processes Employee Leave Requests, Performance Reviews & Training Certifications', () async {
      const bizId = 'biz_phase105_hr';
      final leave = await EnterpriseHrWorkforceEngine.submitLeaveRequest(
        businessId: bizId,
        workerId: 'W-20',
        workerName: 'David Kato',
        leaveType: 'ANNUAL',
        daysRequested: 5,
      );
      expect(EnterpriseHrWorkforceEngine.summarize(bizId).pendingLeavesCount, 1);
      final approved = await EnterpriseHrWorkforceEngine.decideLeaveRequest(
        businessId: bizId,
        leaveId: leave.id,
        approve: true,
        decidedBy: 'Director Musa',
      );
      expect(approved, isTrue);
      expect(leave.status, 'APPROVED');
      expect(EnterpriseHrWorkforceEngine.summarize(bizId).pendingLeavesCount, 0);
      await EnterpriseHrWorkforceEngine.recordWorkforceEvent(
        businessId: bizId,
        workerId: 'W-20',
        workerName: 'David Kato',
        recordType: 'PERFORMANCE_REVIEW',
        title: 'Q4 Retail KPI Appraisal',
        ratingOutOfFive: 4.8,
      );
      await EnterpriseHrWorkforceEngine.recordWorkforceEvent(
        businessId: bizId,
        workerId: 'W-20',
        workerName: 'David Kato',
        recordType: 'TRAINING_CERT',
        title: 'Cold-Chain & POS Compliance SOP',
        ratingOutOfFive: 5.0,
      );
      final summary = EnterpriseHrWorkforceEngine.summarize(bizId);
      expect(summary.averagePerformanceRating, 4.8);
      expect(summary.certifiedTrainingsCount, 1);
    });
    testWidgets('3. EnterpriseHrWorkforceCard renders Attendance/Overtime, Training & Leave approval controls', (tester) async {
      const bizId = 'biz_phase105_ui';
      await EnterpriseHrWorkforceEngine.submitLeaveRequest(
        businessId: bizId,
        workerId: 'W-30',
        workerName: 'Amina',
        leaveType: 'SICK',
        daysRequested: 2,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: EnterpriseHrWorkforceCard(
                businessId: bizId,
                bossName: 'Boss Tariq',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const Key('enterprise_hr_workforce_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('log_sample_shift_overtime_btn')), findsOneWidget);
      expect(find.textContaining('Amina — SICK (2d)'), findsOneWidget);
    });
  });
}