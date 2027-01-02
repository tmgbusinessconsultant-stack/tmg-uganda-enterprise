import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  test('Phase 19 School Fees Governance', () async {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Al-Furqan International Academy',
      bossName: 'Dr. Huda Al-Sulaiti',
      bossPin: '8492',
      phone: '+97470454450',
      type: BusinessType.school,
      planName: 'Enterprise Plan',
      feeUGX: 0,
      currencyCode: 'QAR',
      branchName: 'Main Campus',
      openTime: '07:00',
      closeTime: '16:00',
      managerPin: '6193',
    );
    final bizId = store.activeBusiness.id;
    store.addSchoolStudent(
      studentName: 'Zayd Al-Harbi',
      className: 'Grade 6A',
      guardianPhone: '+97433119988',
      termFeesBilledUGX: 5000.0,
      initialPaidUGX: 2000.0,
    );
    final student = store.schoolStudents.first;
    expect(student.admissionNumber, 'STD-001');
    expect(student.feeBalanceUGX, 3000.0);
    expect(
      store.recordSchoolFeePayment(studentId: student.id, paymentUGX: 3500.0),
      contains('exceeds remaining student balance'),
    );
    expect(
      store.recordSchoolFeePayment(studentId: student.id, paymentUGX: 3000.0),
      isNull,
    );
    expect(student.feeBalanceUGX, 0.0);
    expect(
      store.recordSchoolFeePayment(studentId: student.id, paymentUGX: 100.0),
      contains('already fully settled'),
    );
    store.currentUserRole = 'WORKER';
    expect(
      store.billNewSchoolTerm(
        studentId: student.id,
        additionalTermFeesUGX: 5000.0,
        termLabel: 'Term 2',
      ),
      contains('authorization required'),
    );
    store.currentUserRole = 'BOSS';
    expect(
      store.billNewSchoolTerm(
        studentId: student.id,
        additionalTermFeesUGX: 5000.0,
        termLabel: 'Term 2',
      ),
      isNull,
    );
    expect(student.feeBalanceUGX, 5000.0);
    // FIX: Poll for audit logs — AuditLogService.record is fire-and-forget in store
    var logs = await AuditLogService.recentLogs(businessId: bizId);
    for (
      var i = 0;
      i < 20 &&
          !(logs.any((l) => l.action == 'SCHOOL_STUDENT_ENROLLED') &&
              logs.any((l) => l.action == 'SCHOOL_FEE_PAYMENT_RECORDED') &&
              logs.any((l) => l.action == 'SCHOOL_TERM_BILLED'));
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      logs = await AuditLogService.recentLogs(businessId: bizId);
    }
    expect(logs.any((l) => l.action == 'SCHOOL_STUDENT_ENROLLED'), isTrue);
    expect(logs.any((l) => l.action == 'SCHOOL_FEE_PAYMENT_RECORDED'), isTrue);
    expect(logs.any((l) => l.action == 'SCHOOL_TERM_BILLED'), isTrue);
  });
}
