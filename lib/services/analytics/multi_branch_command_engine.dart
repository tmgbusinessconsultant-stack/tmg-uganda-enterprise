import 'dart:convert';

import 'package:hive/hive.dart';

import '../../core/utils/id_generator.dart';
import '../../models/catalog_item_model.dart';
import '../assets/asset_maintenance_engine.dart';
import '../customers/crm_pipeline_engine.dart';
import '../firebase/enterprise_cloud_sync_service.dart';
import '../governance/approval_workflow_engine.dart';
import '../offline/tmg_store.dart';
import '../procurement/procurement_engine.dart';
import '../security/audit_log_service.dart';

class BranchCommandMetrics {
  final String branchId;
  final String branchName;
  final int healthScore;
  final double totalSales;
  final double totalExpenses;
  final double netProfit;
  final int lowStockCount;
  final int openPoCount;
  final int assetIssuesCount;
  final int openLeadsCount;
  final int pendingApprovalsCount;

  const BranchCommandMetrics({
    required this.branchId,
    required this.branchName,
    required this.healthScore,
    required this.totalSales,
    required this.totalExpenses,
    required this.netProfit,
    required this.lowStockCount,
    required this.openPoCount,
    required this.assetIssuesCount,
    required this.openLeadsCount,
    required this.pendingApprovalsCount,
  });
}

class StockTransferRecord {
  final String id;
  final String businessId;
  final String fromBranchId;
  final String fromBranchName;
  final String toBranchId;
  final String toBranchName;
  final String itemName;
  final int quantity;
  final String transferredBy;
  final DateTime transferredAt;

  const StockTransferRecord({
    required this.id,
    required this.businessId,
    required this.fromBranchId,
    required this.fromBranchName,
    required this.toBranchId,
    required this.toBranchName,
    required this.itemName,
    required this.quantity,
    required this.transferredBy,
    required this.transferredAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'fromBranchId': fromBranchId,
    'fromBranchName': fromBranchName,
    'toBranchId': toBranchId,
    'toBranchName': toBranchName,
    'itemName': itemName,
    'quantity': quantity,
    'transferredBy': transferredBy,
    'transferredAt': transferredAt.toIso8601String(),
  };

  factory StockTransferRecord.fromMap(Map<String, dynamic> m) =>
      StockTransferRecord(
        id: m['id'] as String,
        businessId: m['businessId'] as String,
        fromBranchId: m['fromBranchId'] as String,
        fromBranchName: (m['fromBranchName'] as String?) ?? 'Source Branch',
        toBranchId: m['toBranchId'] as String,
        toBranchName: (m['toBranchName'] as String?) ?? 'Destination Branch',
        itemName: (m['itemName'] as String?) ?? 'Item',
        quantity: (m['quantity'] as num?)?.toInt() ?? 0,
        transferredBy: (m['transferredBy'] as String?) ?? 'Boss',
        transferredAt: m['transferredAt'] != null
            ? (DateTime.tryParse(m['transferredAt'] as String) ??
                  DateTime.now())
            : DateTime.now(),
      );
}

class MultiBranchCommandEngine {
  static const String transferBoxName = 'branch_stock_transfers';
  static Box<String>? _transferBox;
  static final List<StockTransferRecord> _transfers = [];

  static Future<void> initializeTransfers() async {
    if (_transferBox == null || !_transferBox!.isOpen) {
      _transferBox = await Hive.openBox<String>(transferBoxName);
    }
    _transfers.clear();
    for (final raw in _transferBox!.values) {
      try {
        _transfers.add(
          StockTransferRecord.fromMap(
            Map<String, dynamic>.from(jsonDecode(raw) as Map),
          ),
        );
      } catch (_) {}
    }
  }

  static List<StockTransferRecord> transfersForBusiness(String businessId) =>
      _transfers.where((t) => t.businessId == businessId).toList()
        ..sort((a, b) => b.transferredAt.compareTo(a.transferredAt));

  static List<BranchCommandMetrics> buildBranchMatrix(TmgStore store) {
    final biz = store.activeBusiness;
    final prs = ProcurementEngine.requisitionsForBusiness(biz.id);
    final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
    final leads = CrmPipelineEngine.opportunitiesForBusiness(biz.id);
    final aprs = ApprovalWorkflowEngine.requestsForBusiness(biz.id);

    final results = <BranchCommandMetrics>[];

    for (final br in biz.branches) {
      final brRecords = store.records
          .where((r) => r.branchId == br.id)
          .toList();
      final sales = brRecords.fold<double>(
        0,
        (sum, r) => sum + r.totalSalesUGX,
      );
      final recExpenses = brRecords.fold<double>(
        0,
        (sum, r) => sum + r.totalExpensesUGX,
      );
      final recIds = brRecords.map((r) => r.id).toSet();
      final seenExp = <String>{};
      final catExpenses = store.expenses
          .where(
            (e) =>
                e.branchId == br.id &&
                (e.id.isEmpty || seenExp.add(e.id)) &&
                !recIds.contains(e.receiptRef.trim()) &&
                e.category.trim().toLowerCase() != 'supplier payment',
          )
          .fold<double>(0, (sum, e) => sum + e.amountUGX);
      final expenses = recExpenses + catExpenses;
      final profit = sales - expenses;

      final brItems = store.allCatalogItems
          .where((i) => i.businessId == biz.id && i.branchId == br.id)
          .toList();
      final lowStock = brItems
          .where((i) => i.trackStock && i.stockQty <= i.reorderLevel)
          .length;

      final openPos = prs
          .where(
            (p) =>
                p.branchId == br.id &&
                p.stage != ProcurementStage.invoicedAndPaid &&
                p.stage != ProcurementStage.rejected,
          )
          .length;

      final assetIssues = assets
          .where(
            (a) =>
                a.branchId == br.id &&
                (a.status != AssetOperationalStatus.operational ||
                    a.isServiceOverdue),
          )
          .length;

      final openLeads = leads
          .where(
            (l) =>
                l.branchId == br.id && !l.isWon && l.stage != CrmLeadStage.lost,
          )
          .length;

      final pendingApr = aprs
          .where(
            (a) =>
                a.branchId == br.id &&
                a.status == ApprovalDecisionStatus.pending,
          )
          .length;

      int score = 100;
      score -= (lowStock * 5).clamp(0, 20);
      score -= (assetIssues * 8).clamp(0, 24);
      score -= (pendingApr * 6).clamp(0, 18);
      if (profit < 0) score -= 12;
      if (openLeads > 0) score = (score + 3).clamp(0, 100);

      results.add(
        BranchCommandMetrics(
          branchId: br.id,
          branchName: br.name,
          healthScore: score.clamp(0, 100),
          totalSales: sales,
          totalExpenses: expenses,
          netProfit: profit,
          lowStockCount: lowStock,
          openPoCount: openPos,
          assetIssuesCount: assetIssues,
          openLeadsCount: openLeads,
          pendingApprovalsCount: pendingApr,
        ),
      );
    }

    results.sort((a, b) {
      final cmp = b.healthScore.compareTo(a.healthScore);
      if (cmp != 0) return cmp;
      return b.netProfit.compareTo(a.netProfit);
    });
    return results;
  }

  static Future<String?> transferStockBetweenBranches({
    required TmgStore store,
    required String fromBranchId,
    required String toBranchId,
    required String sourceItemId,
    required int quantity,
  }) async {
    if (fromBranchId == toBranchId) {
      return 'Source and destination branches must be different.';
    }
    if (quantity <= 0) {
      return 'Transfer quantity must be greater than 0.';
    }

    final biz = store.activeBusiness;
    final fromBranch = biz.branches
        .where((b) => b.id == fromBranchId)
        .firstOrNull;
    final toBranch = biz.branches.where((b) => b.id == toBranchId).firstOrNull;
    if (fromBranch == null || toBranch == null) {
      return 'Invalid source or destination branch.';
    }

    final srcIdx = store.allCatalogItems.indexWhere(
      (i) =>
          i.id == sourceItemId &&
          i.businessId == biz.id &&
          i.branchId == fromBranchId,
    );
    if (srcIdx == -1) {
      return 'Item not found in ${fromBranch.name}.';
    }

    final srcItem = store.allCatalogItems[srcIdx];
    if (srcItem.trackStock && srcItem.stockQty < quantity) {
      return 'Insufficient stock in ${fromBranch.name} (Available: ${srcItem.stockQty}).';
    }

    if (srcItem.trackStock) {
      srcItem.stockQty -= quantity;
    }

    final dstIdx = store.allCatalogItems.indexWhere(
      (i) =>
          i.businessId == biz.id &&
          i.branchId == toBranchId &&
          i.name.trim().toLowerCase() == srcItem.name.trim().toLowerCase(),
    );

    if (dstIdx != -1) {
      store.allCatalogItems[dstIdx].stockQty += quantity;
    } else {
      store.addCatalogItem(
        CatalogItemModel(
          id: IdGenerator.next('cat_trf'),
          businessId: biz.id,
          branchId: toBranchId,
          name: srcItem.name,
          category: srcItem.category,
          costPriceUGX: srcItem.costPriceUGX,
          sellingPriceUGX: srcItem.sellingPriceUGX,
          trackStock: srcItem.trackStock,
          stockQty: quantity,
          reorderLevel: srcItem.reorderLevel,
          supplierName: srcItem.supplierName,
          supplierPhone: srcItem.supplierPhone,
          barcode: srcItem.barcode,
        ),
      );
    }

    final actor = store.loggedInUserName.isNotEmpty
        ? store.loggedInUserName
        : biz.bossName;
    final record = StockTransferRecord(
      id: IdGenerator.next('TRF'),
      businessId: biz.id,
      fromBranchId: fromBranchId,
      fromBranchName: fromBranch.name,
      toBranchId: toBranchId,
      toBranchName: toBranch.name,
      itemName: srcItem.name,
      quantity: quantity,
      transferredBy: actor,
      transferredAt: DateTime.now(),
    );

    _transfers.insert(0, record);
    if (_transferBox != null && _transferBox!.isOpen) {
      await _transferBox!.put(record.id, jsonEncode(record.toMap()));
    }
    EnterpriseCloudSyncService.enqueueMutation(
      domain: 'stock_transfers',
      businessId: biz.id,
      recordId: record.id,
      payload: record.toMap(),
    );
    await AuditLogService.record(
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: actor,
      businessId: biz.id,
      action: 'BRANCH_STOCK_TRANSFERRED',
      details:
          'Transferred $quantity x ${srcItem.name} from ${fromBranch.name} to ${toBranch.name} (${record.id}).',
    );
    return null;
  }

  static Future<void> clearTransfersForTest() async {
    _transfers.clear();
    if (_transferBox != null && _transferBox!.isOpen) {
      await _transferBox!.clear();
    }
  }
}
