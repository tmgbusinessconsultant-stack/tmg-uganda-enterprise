import '../../core/constants/bos_architecture.dart';
import '../../core/constants/business_types.dart';
import '../../core/utils/currency_service.dart';
import '../../models/catalog_item_model.dart';
import '../../models/supplier_order.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';

enum ProcurementStage {
  pendingApproval,
  approved,
  poIssued,
  delivered,
  invoicedAndPaid,
  rejected,
}

class ProcurementRequisition {
  final String id;
  final String businessId;
  final String branchId;
  final String requestedBy;
  final String supplierId;
  final String supplierName;
  final String currencyCode;
  final List<OrderItem> items;
  final String notes;
  final DateTime createdAt;
  ProcurementStage stage;
  String? approvedBy;
  DateTime? approvedAt;
  String? linkedOrderId;
  String? supplierInvoiceRef;
  double amountPaid;
  String? rejectionReason;

  ProcurementRequisition({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.requestedBy,
    required this.supplierId,
    required this.supplierName,
    required this.currencyCode,
    required this.items,
    this.notes = '',
    DateTime? createdAt,
    this.stage = ProcurementStage.pendingApproval,
    this.approvedBy,
    this.approvedAt,
    this.linkedOrderId,
    this.supplierInvoiceRef,
    this.amountPaid = 0,
    this.rejectionReason,
  }) : createdAt = createdAt ?? DateTime.now();

  double get totalAmount => items.fold<double>(0, (sum, item) => sum + item.lineTotal);
  double get balanceDue => (totalAmount - amountPaid).clamp(0, double.infinity);
}

class ProcurementEngine {
  static final List<ProcurementRequisition> _requisitions = [];

  static List<ProcurementRequisition> requisitionsForBusiness(String businessId) =>
      _requisitions.where((r) => r.businessId == businessId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  static void clearForTest() => _requisitions.clear();

  static ProcurementRequisition createPurchaseRequest({
    required TmgStore store,
    required String branchId,
    required String supplierId,
    required List<OrderItem> items,
    String notes = '',
    double approvalThreshold = 500000,
  }) {
    final biz = store.activeBusiness;
    final sup = store.allSuppliers.where((s) => s.id == supplierId).firstOrNull;
    final resolvedSupplierName = sup?.name ?? 'Verified Marketplace Supplier';
    final estTotal = items.fold<double>(0, (s, i) => s + i.lineTotal);
    final isBoss = store.isOwnerRole;
    final needsApproval = !isBoss || estTotal >= approvalThreshold;

    final req = ProcurementRequisition(
      id: 'PR-${DateTime.now().microsecondsSinceEpoch % 1000000}',
      businessId: biz.id,
      branchId: branchId,
      requestedBy: store.loggedInUserName.isNotEmpty ? store.loggedInUserName : biz.bossName,
      supplierId: supplierId,
      supplierName: resolvedSupplierName,
      currencyCode: biz.currencyCode,
      items: List<OrderItem>.from(items),
      notes: notes.trim(),
      stage: needsApproval ? ProcurementStage.pendingApproval : ProcurementStage.approved,
      approvedBy: needsApproval ? null : biz.bossName,
      approvedAt: needsApproval ? null : DateTime.now(),
    );

    _requisitions.insert(0, req);
    store.queueNotificationOutbox(
      channel: 'IN_APP',
      recipient: biz.phone,
      title: needsApproval
          ? 'Approval Needed: ${req.id} (${CurrencyService.format(estTotal, biz.currencyCode)})'
          : 'Purchase Request ${req.id} Created',
      body: 'Supplier: $resolvedSupplierName • ${items.length} line item(s) • Pillar: ${BosGovernanceGuard.pillarForRoute('procurement_engine').name}',
    );
    return req;
  }

  static String? approveRequisition({
    required TmgStore store,
    required String requisitionId,
  }) {
    final idx = _requisitions.indexWhere((r) => r.id == requisitionId);
    if (idx == -1) return 'Purchase request not found.';
    final req = _requisitions[idx];
    if (req.stage == ProcurementStage.rejected) {
      return 'Cannot approve a rejected purchase request.';
    }
    if (!store.isOwnerRole && !store.isSupervisorRole) {
      return 'Only Boss or Supervisor can approve procurement requests.';
    }
    req.stage = ProcurementStage.approved;
    req.approvedBy = store.loggedInUserName.isNotEmpty
        ? store.loggedInUserName
        : store.activeBusiness.bossName;
    req.approvedAt = DateTime.now();
    return null;
  }

  static SupplierOrder? issuePurchaseOrder({
    required TmgStore store,
    required String requisitionId,
    DateTime? neededBy,
    String paymentMethod = 'Credit',
  }) {
    final idx = _requisitions.indexWhere((r) => r.id == requisitionId);
    if (idx == -1) return null;
    final req = _requisitions[idx];
    if (req.stage != ProcurementStage.approved) return null;

    final biz = store.activeBusiness;
    final branchName = biz.branches
            .where((b) => b.id == req.branchId)
            .map((b) => b.name)
            .firstOrNull ??
        'Main Branch';
    final now = DateTime.now();
    final poId = 'PO-${now.microsecondsSinceEpoch % 1000000}';
    final symbol = req.currencyCode == 'USD' ? '\$' : req.currencyCode;

    final order = SupplierOrder(
      id: poId,
      companyId: biz.id,
      supplierId: req.supplierId,
      supplierName: req.supplierName,
      branchId: req.branchId,
      branchName: branchName,
      currencyCode: req.currencyCode,
      currencySymbol: symbol,
      items: List<OrderItem>.from(req.items),
      note: req.notes.isEmpty ? 'Issued from ${req.id}' : '${req.notes} (${req.id})',
      neededBy: neededBy ?? now.add(const Duration(days: 2)),
      paymentMethod: paymentMethod,
      status: SupplierOrderStatus.pending,
      totalAmount: req.totalAmount,
      createdAt: now,
      updatedAt: now,
    );

    store.allSupplierOrders.insert(0, order);
    req.stage = ProcurementStage.poIssued;
    req.linkedOrderId = poId;

    final supIdx = store.allSuppliers.indexWhere((s) => s.id == req.supplierId);
    if (supIdx != -1) {
      store.allSuppliers[supIdx].totalPurchasedUGX += req.totalAmount;
    }

    store.queueNotificationOutbox(
      channel: 'WHATSAPP',
      recipient: store.allSuppliers.where((s) => s.id == req.supplierId).map((s) => s.phone).firstOrNull ?? biz.phone,
      title: 'Purchase Order $poId Issued',
      body: 'PO $poId from ${biz.bossName} ($branchName): ${req.items.length} item(s), Total ${CurrencyService.format(req.totalAmount, req.currencyCode)}.',
    );
    return order;
  }

  static String? receiveDeliveryAndRestock({
    required TmgStore store,
    required String requisitionId,
    required String supplierInvoiceRef,
  }) {
    final idx = _requisitions.indexWhere((r) => r.id == requisitionId);
    if (idx == -1) return 'Purchase request not found.';
    final req = _requisitions[idx];
    if (req.stage != ProcurementStage.poIssued) {
      return 'Purchase order must be issued before receiving delivery.';
    }

    final biz = store.activeBusiness;
    final cfg = BusinessTypeConfig.configs[biz.businessType] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;

    for (final line in req.items) {
      final existingIdx = store.allCatalogItems.indexWhere(
        (c) =>
            c.businessId == biz.id &&
            (c.branchId == req.branchId || c.branchId == 'ALL') &&
            c.name.trim().toLowerCase() == line.name.trim().toLowerCase(),
      );
      if (existingIdx != -1) {
        store.allCatalogItems[existingIdx].stockQty += line.qty;
      } else {
        store.addCatalogItem(
          CatalogItemModel(
            id: 'cat_${DateTime.now().microsecondsSinceEpoch}_${line.name.hashCode.abs()}',
            businessId: biz.id,
            branchId: req.branchId,
            name: line.name,
            category: cfg.title,
            costPriceUGX: line.expectedPrice,
            sellingPriceUGX: (line.expectedPrice * 1.2).roundToDouble(),
            stockQty: line.qty,
            reorderLevel: (line.qty / 3).round().clamp(5, 50),
            trackStock: true,
          ),
        );
      }
    }

    if (req.linkedOrderId != null) {
      final orderIdx = store.allSupplierOrders.indexWhere((o) => o.id == req.linkedOrderId);
      if (orderIdx != -1) {
        final existingOrder = store.allSupplierOrders[orderIdx];
        store.allSupplierOrders[orderIdx] = existingOrder.copyWith(
          status: SupplierOrderStatus.delivered,
          deliveryNote: 'Received against Invoice ${supplierInvoiceRef.trim()}',
          updatedAt: DateTime.now(),
        );
      }
    }

    req.stage = ProcurementStage.delivered;
    req.supplierInvoiceRef = supplierInvoiceRef.trim();

    AuditLogService.record(
      businessId: biz.id,
      actorRole: store.currentUserRole ?? 'BOSS',
      actorName: store.loggedInUserName.isEmpty ? biz.bossName : store.loggedInUserName,
      action: 'PROCUREMENT_DELIVERY_RECEIVED',
      details: 'Received ${req.items.length} line(s) for ${req.linkedOrderId} (Invoice ${req.supplierInvoiceRef}) & updated stock.',
    );
    return null;
  }

  static String? settleSupplierInvoice({
    required TmgStore store,
    required String requisitionId,
    required double paymentAmount,
  }) {
    final idx = _requisitions.indexWhere((r) => r.id == requisitionId);
    if (idx == -1) return 'Purchase request not found.';
    final req = _requisitions[idx];
    if (paymentAmount <= 0) return 'Payment amount must be greater than 0.';
    final err = store.recordSupplierPayment(
      supplierId: req.supplierId,
      amount: paymentAmount,
    );
    if (err != null) return err;
    req.amountPaid += paymentAmount;
    if (req.balanceDue <= 0) {
      req.stage = ProcurementStage.invoicedAndPaid;
    }
    return null;
  }
}

