import '../../models/business_model.dart';
import '../../models/supplier_model.dart';
import '../../models/supplier_order.dart';
import '../../models/water_customer_model.dart';

class IntegrityIssue {
  final String code;
  final String severity; // WARNING | CRITICAL
  final String message;
  const IntegrityIssue({
    required this.code,
    required this.severity,
    required this.message,
  });
}

class IntegrityReport {
  final List<IntegrityIssue> issues;
  final DateTime checkedAt;
  const IntegrityReport({required this.issues, required this.checkedAt});
  bool get isClean => issues.isEmpty;
}

class IntegrityValidator {
  static IntegrityReport validate({
    required List<BusinessModel> businesses,
    required List<SupplierModel> suppliers,
    required List<SupplierOrder> orders,
    required List<WaterCustomerModel> waterCustomers,
  }) {
    final issues = <IntegrityIssue>[];
    final seenBiz = <String>{};
    for (final b in businesses) {
      if (!seenBiz.add(b.id)) {
        issues.add(
          IntegrityIssue(
            code: 'DUPLICATE_BUSINESS_ID',
            severity: 'WARNING',
            message:
                'Duplicate business ID detected (${b.id} - ${b.bossName}). Flagged for manual review; not deleted.',
          ),
        );
      }
      final seenBranches = <String>{};
      for (final br in b.branches) {
        if (!seenBranches.add(br.id)) {
          issues.add(
            IntegrityIssue(
              code: 'DUPLICATE_BRANCH_ID',
              severity: 'WARNING',
              message: 'Duplicate branch ID ${br.id} in ${b.bossName}.',
            ),
          );
        }
      }
    }

    for (final s in suppliers) {
      if (s.status == SupplierAccountStatus.active &&
          s.pinHash.trim().isEmpty) {
        issues.add(
          IntegrityIssue(
            code: 'SUPPLIER_MISSING_PIN',
            severity: 'CRITICAL',
            message:
                'Active supplier ${s.supplierCode} (${s.name}) has no PIN hash configured.',
          ),
        );
      }
    }

    for (final o in orders) {
      if (!seenBiz.contains(o.companyId)) {
        issues.add(
          IntegrityIssue(
            code: 'ORPHAN_SUPPLIER_ORDER',
            severity: 'WARNING',
            message:
                'Order ${o.id} references unknown companyId ${o.companyId}.',
          ),
        );
      }
    }

    for (final wc in waterCustomers) {
      if (wc.meterNumber.trim().isEmpty) {
        issues.add(
          IntegrityIssue(
            code: 'WATER_MISSING_METER',
            severity: 'WARNING',
            message:
                'Water customer ${wc.customerCode} (${wc.fullName}) is missing a meter number.',
          ),
        );
      }
    }

    return IntegrityReport(
      issues: List.unmodifiable(issues),
      checkedAt: DateTime.now(),
    );
  }
}
