import '../../core/constants/business_types.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';

class IndustryMigrationImpact {
  final BusinessType fromSector;
  final BusinessType toSector;
  final int activeCatalogItems;
  final int activeRecords;
  final int sectorSpecificRecords;
  final List<String> warnings;
  final List<String> preservedModules;
  final bool requiresExecutiveApproval;
  const IndustryMigrationImpact({
    required this.fromSector,
    required this.toSector,
    required this.activeCatalogItems,
    required this.activeRecords,
    required this.sectorSpecificRecords,
    required this.warnings,
    required this.preservedModules,
    required this.requiresExecutiveApproval,
  });
}

class IndustryMigrationService {
  static IndustryMigrationImpact assessImpact({
    required TmgStore store,
    required BusinessType targetSector,
  }) {
    final biz = store.activeBusiness;
    final fromSector = biz.businessType;
    final fromCfg = BusinessTypeConfig.configs[fromSector]!;
    final toCfg = BusinessTypeConfig.configs[targetSector]!;
    final itemsCount = store.allCatalogItems
        .where((i) => i.businessId == biz.id)
        .length;
    final recordsCount = store.records.length;
    int sectorRecords = 0;
    final warnings = <String>[];
    if (fromSector == BusinessType.pharmacy && store.prescriptions.isNotEmpty) {
      sectorRecords += store.prescriptions.length;
      warnings.add(
        '${store.prescriptions.length} pharmacy prescription(s) will be archived in read-only compliance mode.',
      );
    }
    if (fromSector == BusinessType.school && store.schoolStudents.isNotEmpty) {
      sectorRecords += store.schoolStudents.length;
      warnings.add(
        '${store.schoolStudents.length} student admission/tuition record(s) will move to archive view.',
      );
    }
    if (fromSector == BusinessType.restaurant &&
        store.restaurantOrders.isNotEmpty) {
      sectorRecords += store.restaurantOrders.length;
      warnings.add(
        '${store.restaurantOrders.length} kitchen & table order(s) will no longer appear on active KDS screens.',
      );
    }
    if (fromCfg.trackExpiry && !toCfg.trackExpiry) {
      warnings.add(
        'Expiry date alerts are disabled by default in ${toCfg.title}; existing expiry dates remain stored safely.',
      );
    }
    if (fromCfg.trackBatchNumber && !toCfg.trackBatchNumber) {
      warnings.add('Batch number enforcement will relax under ${toCfg.title}.');
    }
    if (fromSector != targetSector && itemsCount > 0) {
      warnings.add(
        '$itemsCount existing catalog item(s) will remain accessible and adopt ${toCfg.itemLabel} labels.',
      );
    }
    return IndustryMigrationImpact(
      fromSector: fromSector,
      toSector: targetSector,
      activeCatalogItems: itemsCount,
      activeRecords: recordsCount,
      sectorSpecificRecords: sectorRecords,
      warnings: warnings,
      preservedModules: const [
        'Accounting Ledger & Tax Reconciliation',
        'Multi-Branch Staff & RBAC PINs',
        'Power BI & Excel/PDF Exports',
        'Audit Trail & Governance Vault',
      ],
      requiresExecutiveApproval:
          fromSector != targetSector && (itemsCount > 0 || sectorRecords > 0),
    );
  }

  static Future<bool> executeApprovedMigration({
    required TmgStore store,
    required BusinessType targetSector,
    required String approvedBy,
  }) async {
    if (store.isWorkerRole || store.currentUserRole == 'SUPPLIER') return false;
    final impact = assessImpact(store: store, targetSector: targetSector);
    if (impact.fromSector == targetSector) return true;
    store.changeBusinessType(targetSector);
    await AuditLogService.record(
      businessId: store.activeBusiness.id,
      actorName: approvedBy.trim().isEmpty
          ? 'Executive Owner'
          : approvedBy.trim(),
      actorRole: store.currentUserRole ?? 'BOSS',
      action: 'INDUSTRY_SECTOR_MIGRATED',
      details:
          'Migrated sector from ${impact.fromSector.name.toUpperCase()} to ${targetSector.name.toUpperCase()} (Catalog: ${impact.activeCatalogItems}, SectorRecords: ${impact.sectorSpecificRecords}, Warnings: ${impact.warnings.length})',
    );
    return true;
  }
}
