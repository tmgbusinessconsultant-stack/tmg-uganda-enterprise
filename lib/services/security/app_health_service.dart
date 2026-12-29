import '../../models/business_model.dart';
import '../../models/supplier_model.dart';
import '../../models/supplier_order.dart';
import '../../models/water_customer_model.dart';
import 'integrity_validator.dart';
import 'migration_service.dart';
import 'update_service.dart';

class SystemHealthSnapshot {
  final int schemaVersion;
  final int migratedCount;
  final IntegrityReport integrityReport;
  final DateTime checkedAt;

  const SystemHealthSnapshot({
    required this.schemaVersion,
    required this.migratedCount,
    required this.integrityReport,
    required this.checkedAt,
  });

  bool get isHealthy => integrityReport.isClean;

  String get summaryLabel => isHealthy
      ? 'System Healthy (v${UpdateService.appVersion}+${UpdateService.appBuildNumber} | Schema v$schemaVersion | 0 issues)'
      : '${integrityReport.issues.length} Integrity Notice(s) Flagged for Review';
}

class AppHealthService {
  static Future<SystemHealthSnapshot> runDiagnostics({
    required List<BusinessModel> businesses,
    required List<SupplierModel> suppliers,
    required List<SupplierOrder> orders,
    required List<WaterCustomerModel> waterCustomers,
  }) async {
    final migration = MigrationService.runMigrations(businesses: businesses);
    final integrity = IntegrityValidator.validate(
      businesses: businesses,
      suppliers: suppliers,
      orders: orders,
      waterCustomers: waterCustomers,
    );
    return SystemHealthSnapshot(
      schemaVersion: migration.schemaVersion,
      migratedCount: migration.migratedCount,
      integrityReport: integrity,
      checkedAt: DateTime.now(),
    );
  }
}
