import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  test(
    'Phase 24 HR & Payroll Governance: Duplicate clock-in/out guards, RBAC payroll auth, duplicate payslip lock & audit trail',
    () async {
      final store = TmgStore();
      store.registerNewClient(
        businessName: 'Doha Logistics & Services',
        bossName: 'Faisal Al-Marri',
        bossPin: '8492',
        phone: '+97470454450',
        type: BusinessType.retail,
        planName: 'Enterprise Plan',
        feeUGX: 0,
        currencyCode: 'QAR',
        branchName: 'Main Hub',
        openTime: '08:00',
        closeTime: '22:00',
      managerPin: '6193'
      );
      final bizId = store.activeBusiness.id;
      final branchId = store.activeBusiness.branches.first.id;

      // 1. Attendance duplicate clock-in & duplicate clock-out protection
      expect(
        store.clockInWorker(
          branchId: branchId,
          workerId: 'wrk_01',
          workerName: 'Rami Haddad',
        ),
        isNull,
      );
      expect(
        store.clockInWorker(
          branchId: branchId,
          workerId: 'wrk_01',
          workerName: 'Rami Haddad',
        ),
        contains('already clocked in'),
      );
      expect(store.clockOutWorker('wrk_01'), isNull);
      expect(
        store.clockOutWorker('wrk_01'),
        contains('No active open shift'),
      );

      // 2. Worker blocked from generating payroll
      store.currentUserRole = 'WORKER';
      expect(
        store.generatePayslip(
          branchId: branchId,
          workerId: 'wrk_01',
          workerName: 'Rami Haddad',
          monthLabel: '2026-12',
          baseSalaryUGX: 6000.0,
        ),
        contains('authorization required'),
      );

      // 3. Boss generates payslip, deductions ceiling checked & duplicate month blocked
      store.currentUserRole = 'BOSS';
      expect(
        store.generatePayslip(
          branchId: branchId,
          workerId: 'wrk_01',
          workerName: 'Rami Haddad',
          monthLabel: '2026-12',
          baseSalaryUGX: 6000.0,
          otherDeductionsUGX: 7000.0,
        ),
        contains('cannot exceed gross salary'),
      );
      expect(
        store.generatePayslip(
          branchId: branchId,
          workerId: 'wrk_01',
          workerName: 'Rami Haddad',
          monthLabel: '2026-12',
          baseSalaryUGX: 6000.0,
          allowancesUGX: 500.0,
          otherDeductionsUGX: 200.0,
        ),
        isNull,
      );
      expect(store.payslips.first.netPayUGX, 6300.0);
      expect(
        store.generatePayslip(
          branchId: branchId,
          workerId: 'wrk_01',
          workerName: 'Rami Haddad',
          monthLabel: '2026-12',
          baseSalaryUGX: 6000.0,
        ),
        contains('already exists'),
      );

      // 4. Verify immutable HR & Payroll audit trail
      var logs = await AuditLogService.recentLogs(businessId: bizId);
      for (var i = 0;
          i < 20 &&
          !(logs.any((l) => l.action == 'ATTENDANCE_CLOCKED_IN') &&
          logs.any((l) => l.action == 'ATTENDANCE_CLOCKED_OUT') &&
          logs.any((l) => l.action == 'PAYSLIP_GENERATED'));
          i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        logs = await AuditLogService.recentLogs(businessId: bizId);
      }
      expect(logs.any((l) => l.action == 'ATTENDANCE_CLOCKED_IN'), isTrue);
      expect(logs.any((l) => l.action == 'ATTENDANCE_CLOCKED_OUT'), isTrue);
      expect(logs.any((l) => l.action == 'PAYSLIP_GENERATED'), isTrue);
    },
  );
}