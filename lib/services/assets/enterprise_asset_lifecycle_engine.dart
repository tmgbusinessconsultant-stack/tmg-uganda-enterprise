import 'dart:convert';

import 'package:hive/hive.dart';

import '../accounting/enterprise_accounting_engine.dart';
import '../security/audit_log_service.dart';

class AssetServiceEntry {
  final String id;
  final String technicianName;
  final String notes;
  final double serviceCost;
  final DateTime servicedAtUtc;

  const AssetServiceEntry({
    required this.id,
    required this.technicianName,
    required this.notes,
    required this.serviceCost,
    required this.servicedAtUtc,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'technicianName': technicianName,
    'notes': notes,
    'serviceCost': serviceCost,
    'servicedAtUtc': servicedAtUtc.toIso8601String(),
  };
}

class EnterpriseFixedAsset {
  final String id;
  final String businessId;
  final String branchId;
  final String assetTag;
  final String name;
  final String category;
  final double purchaseCost;
  final double salvageValue;
  final int usefulLifeYears;
  double accumulatedDepreciation;
  final DateTime warrantyExpiryUtc;
  DateTime nextMaintenanceUtc;
  final List<AssetServiceEntry> serviceHistory;

  EnterpriseFixedAsset({
    required this.id,
    required this.businessId,
    this.branchId = 'MAIN',
    required this.assetTag,
    required this.name,
    required this.category,
    required this.purchaseCost,
    this.salvageValue = 0.0,
    this.usefulLifeYears = 5,
    this.accumulatedDepreciation = 0.0,
    required this.warrantyExpiryUtc,
    required this.nextMaintenanceUtc,
    List<AssetServiceEntry>? serviceHistory,
  }) : serviceHistory = serviceHistory ?? <AssetServiceEntry>[];

  double get netBookValue => double.parse(
    (purchaseCost - accumulatedDepreciation)
        .clamp(salvageValue, purchaseCost)
        .toStringAsFixed(2),
  );

  double get annualStraightLineDepreciation {
    final years = usefulLifeYears <= 0 ? 1 : usefulLifeYears;
    final depreciable = (purchaseCost - salvageValue).clamp(0.0, purchaseCost);
    return double.parse((depreciable / years).toStringAsFixed(2));
  }

  bool isMaintenanceDue([DateTime? nowOverride]) {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    return !nextMaintenanceUtc.isAfter(now);
  }

  bool isWarrantyExpiringSoon([DateTime? nowOverride]) {
    final now = (nowOverride ?? DateTime.now()).toUtc();
    return warrantyExpiryUtc.difference(now).inDays <= 30;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'assetTag': assetTag,
    'name': name,
    'category': category,
    'purchaseCost': purchaseCost,
    'salvageValue': salvageValue,
    'usefulLifeYears': usefulLifeYears,
    'accumulatedDepreciation': accumulatedDepreciation,
    'warrantyExpiryUtc': warrantyExpiryUtc.toIso8601String(),
    'nextMaintenanceUtc': nextMaintenanceUtc.toIso8601String(),
    'serviceHistory': serviceHistory.map((s) => s.toMap()).toList(),
  };
}

class AssetFleetSummary {
  final int totalAssets;
  final double totalPurchaseCost;
  final double totalNetBookValue;
  final int maintenanceDueCount;
  final int warrantyAlertsCount;

  const AssetFleetSummary({
    required this.totalAssets,
    required this.totalPurchaseCost,
    required this.totalNetBookValue,
    required this.maintenanceDueCount,
    required this.warrantyAlertsCount,
  });
}

/// Phase 10.9 (v3.79.0): Enterprise Asset Register, Depreciation, Maintenance & Warranty Tracking
class EnterpriseAssetLifecycleEngine {
  static const String _boxName = 'enterprise_fixed_assets_v1';
  static final List<EnterpriseFixedAsset> _assets = <EnterpriseFixedAsset>[];

  static List<EnterpriseFixedAsset> assetsForBusiness(String businessId) =>
      _assets.where((a) => a.businessId == businessId.trim()).toList();

  static Future<void> _persist(String businessId) async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      await box.put(
        businessId.trim(),
        jsonEncode(
          assetsForBusiness(businessId).map((a) => a.toMap()).toList(),
        ),
      );
    } catch (e) {
      // Safe offline/test fallback
    }
  }

  static Future<EnterpriseFixedAsset> registerAsset({
    required String businessId,
    String branchId = 'MAIN',
    required String assetTag,
    required String name,
    required String category,
    required double purchaseCost,
    double salvageValue = 0.0,
    int usefulLifeYears = 5,
    required DateTime warrantyExpiryUtc,
    required DateTime nextMaintenanceUtc,
    required String registeredBy,
    bool postCapitalizationToGl = true,
  }) async {
    final now = DateTime.now().toUtc();
    final asset = EnterpriseFixedAsset(
      id: 'AST-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      branchId: branchId.trim(),
      assetTag: assetTag.trim(),
      name: name.trim(),
      category: category.trim(),
      purchaseCost: purchaseCost,
      salvageValue: salvageValue,
      usefulLifeYears: usefulLifeYears,
      warrantyExpiryUtc: warrantyExpiryUtc.toUtc(),
      nextMaintenanceUtc: nextMaintenanceUtc.toUtc(),
    );
    _assets.insert(0, asset);

    if (postCapitalizationToGl && purchaseCost > 0) {
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: businessId,
        reference: 'CAP-${asset.assetTag}',
        description: 'Capitalize Fixed Asset: ${asset.name}',
        postedBy: registeredBy,
        lines: [
          JournalLine(
            accountCode: '1500',
            debit: purchaseCost,
            memo: 'Fixed Equipment (${asset.assetTag})',
          ),
          JournalLine(
            accountCode: '1000',
            credit: purchaseCost,
            memo: 'Cash / Equipment settlement',
          ),
        ],
      );
    }

    await AuditLogService.record(
      businessId: businessId,
      actorName: registeredBy,
      actorRole: 'ASSET_MANAGER',
      action: 'FIXED_ASSET_REGISTERED',
      details:
          'Registered ${asset.assetTag} (${asset.name}) • Cost ${purchaseCost.toStringAsFixed(0)}',
    );
    await _persist(businessId);
    return asset;
  }

  static Future<double> runAnnualDepreciation({
    required String businessId,
    required String assetId,
    required String runBy,
    bool postToGl = true,
  }) async {
    final idx = _assets.indexWhere(
      (a) => a.businessId == businessId.trim() && a.id == assetId,
    );
    if (idx < 0) return 0.0;
    final asset = _assets[idx];
    final maxDep =
        (asset.purchaseCost -
                asset.salvageValue -
                asset.accumulatedDepreciation)
            .clamp(0.0, asset.purchaseCost);
    final charge = asset.annualStraightLineDepreciation.clamp(0.0, maxDep);
    if (charge <= 0) return 0.0;

    asset.accumulatedDepreciation = double.parse(
      (asset.accumulatedDepreciation + charge).toStringAsFixed(2),
    );

    if (postToGl) {
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: businessId,
        reference: 'DEP-${asset.assetTag}',
        description: 'Annual Straight-Line Depreciation: ${asset.name}',
        postedBy: runBy,
        lines: [
          JournalLine(
            accountCode: '5100',
            debit: charge,
            memo: 'Depreciation expense (${asset.assetTag})',
          ),
          JournalLine(
            accountCode: '1500',
            credit: charge,
            memo: 'Accumulated depreciation (${asset.assetTag})',
          ),
        ],
      );
    }

    await AuditLogService.record(
      businessId: businessId,
      actorName: runBy,
      actorRole: 'ACCOUNTANT',
      action: 'ASSET_DEPRECIATION_POSTED',
      details:
          'Depreciated ${asset.assetTag} by ${charge.toStringAsFixed(2)} (NBV: ${asset.netBookValue})',
    );
    await _persist(businessId);
    return charge;
  }

  static Future<AssetServiceEntry?> logMaintenanceService({
    required String businessId,
    required String assetId,
    required String technicianName,
    required String notes,
    double serviceCost = 0.0,
    int nextServiceIntervalDays = 90,
  }) async {
    final idx = _assets.indexWhere(
      (a) => a.businessId == businessId.trim() && a.id == assetId,
    );
    if (idx < 0) return null;
    final asset = _assets[idx];
    final now = DateTime.now().toUtc();
    final srv = AssetServiceEntry(
      id: 'SRV-${now.microsecondsSinceEpoch}',
      technicianName: technicianName.trim(),
      notes: notes.trim(),
      serviceCost: serviceCost,
      servicedAtUtc: now,
    );
    asset.serviceHistory.insert(0, srv);
    asset.nextMaintenanceUtc = now.add(Duration(days: nextServiceIntervalDays));

    await AuditLogService.record(
      businessId: businessId,
      actorName: technicianName,
      actorRole: 'TECHNICIAN',
      action: 'ASSET_MAINTENANCE_LOGGED',
      details: 'Serviced ${asset.assetTag} (${asset.name}): ${srv.notes}',
    );
    await _persist(businessId);
    return srv;
  }

  static AssetFleetSummary summarize(
    String businessId, {
    DateTime? nowOverride,
  }) {
    final list = assetsForBusiness(businessId);
    double cost = 0.0;
    double nbv = 0.0;
    int maintDue = 0;
    int warrantySoon = 0;

    for (final a in list) {
      cost += a.purchaseCost;
      nbv += a.netBookValue;
      if (a.isMaintenanceDue(nowOverride)) maintDue++;
      if (a.isWarrantyExpiringSoon(nowOverride)) warrantySoon++;
    }

    return AssetFleetSummary(
      totalAssets: list.length,
      totalPurchaseCost: double.parse(cost.toStringAsFixed(2)),
      totalNetBookValue: double.parse(nbv.toStringAsFixed(2)),
      maintenanceDueCount: maintDue,
      warrantyAlertsCount: warrantySoon,
    );
  }

  static void resetForTesting() {
    _assets.clear();
  }
}
