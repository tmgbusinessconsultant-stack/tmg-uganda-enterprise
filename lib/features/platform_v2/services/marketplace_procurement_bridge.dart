import '../../../models/supplier_order.dart';
import '../../../services/offline/tmg_store.dart';
import '../../../services/procurement/procurement_engine.dart';
import '../../../services/security/audit_log_service.dart';
import '../models/marketplace_quotation.dart';
import 'marketplace_rfq_policy.dart';

class MarketplaceProcurementConversionResult {
  final bool success;
  final bool wasAlreadyConverted;
  final ProcurementRequisition? requisition;
  final String message;

  const MarketplaceProcurementConversionResult({
    required this.success,
    this.wasAlreadyConverted = false,
    this.requisition,
    required this.message,
  });
}

/// Narrow, idempotent adapter connecting an accepted MarketplaceQuotation
/// to the existing ProcurementEngine without duplicating procurement logic.
class MarketplaceProcurementBridge {
  static final Map<String, String> _convertedQuotationToReqId = {};

  static void clearForTest() => _convertedQuotationToReqId.clear();

  static Future<MarketplaceProcurementConversionResult>
  convertAcceptedQuotation({
    required TmgStore store,
    required MarketplaceQuotation quotation,
    required String branchId,
    required String currentUserUid,
    bool isPlatformAdmin = false,
    bool isPublicBuyerMode = false,
  }) async {
    final buyerBiz = store.activeBusiness;

    // 1. Actor authorization check
    final actor = MarketplaceRfqPolicy.resolveActor(
      isPlatformAdmin: isPlatformAdmin,
      activeBusinessId: buyerBiz.id,
      currentUserUid: currentUserUid,
      sellerBusinessId: quotation.sellerBusinessId,
      buyerBusinessId: quotation.buyerBusinessId,
      buyerUid: quotation.buyerUid,
      isPublicBuyerMode: isPublicBuyerMode,
    );

    if (actor != MarketplaceRfqActor.buyer &&
        actor != MarketplaceRfqActor.platformAdmin) {
      return const MarketplaceProcurementConversionResult(
        success: false,
        message:
            'Only the authorized buyer business can convert this quotation.',
      );
    }

    if (buyerBiz.id.trim() == quotation.sellerBusinessId.trim()) {
      return const MarketplaceProcurementConversionResult(
        success: false,
        message: 'A seller cannot convert their own marketplace quotation into a buyer order.',
      );
    }

    // 2. Status & expiry check
    final normalizedStatus = MarketplaceRfqPolicy.normalizeStatus(
      quotation.status,
    );
    if (normalizedStatus != MarketplaceRfqPolicy.statusAccepted &&
        normalizedStatus != MarketplaceRfqPolicy.statusConverted) {
      return MarketplaceProcurementConversionResult(
        success: false,
        message:
            'Quotation must be ACCEPTED by the buyer before conversion (current: $normalizedStatus).',
      );
    }
    if (quotation.isExpired &&
        normalizedStatus != MarketplaceRfqPolicy.statusConverted) {
      return const MarketplaceProcurementConversionResult(
        success: false,
        message: 'Quotation has expired. Request an updated quotation from the seller.',
      );
    }

    // 3. Commercial integrity check
    final integrityError = quotation.validateCommercialIntegrity();
    if (integrityError != null) {
      return MarketplaceProcurementConversionResult(
        success: false,
        message: integrityError,
      );
    }

    // 4. Idempotency check (prevent duplicate order creation)
    final existingReqId = _convertedQuotationToReqId[quotation.quotationId];
    if (existingReqId != null) {
      final existingReq = ProcurementEngine.requisitionsForBusiness(buyerBiz.id)
          .where((r) => r.id == existingReqId)
          .firstOrNull;
      if (existingReq != null) {
        return MarketplaceProcurementConversionResult(
          success: true,
          wasAlreadyConverted: true,
          requisition: existingReq,
          message:
              'Quotation already converted to Purchase Request ${existingReq.id}.',
        );
      }
    }

    // 5. Build OrderItems including tax/delivery lines if present
    final orderItems = [
      ...quotation.lineItems.map((l) => l.toOrderItem()),
      if (quotation.taxAmount > 0)
        OrderItem(
          name: 'Marketplace Quote Tax (${quotation.quotationId})',
          qty: 1,
          unit: 'charge',
          expectedPrice: quotation.taxAmount,
        ),
      if (quotation.deliveryFee > 0)
        OrderItem(
          name: 'Marketplace Delivery (${quotation.deliveryTerms})',
          qty: 1,
          unit: 'service',
          expectedPrice: quotation.deliveryFee,
        ),
    ];
    final resolvedBranchId = branchId.trim().isNotEmpty
        ? branchId.trim()
        : (buyerBiz.branches.isNotEmpty
              ? buyerBiz.branches.first.id
              : 'main_branch');
    final req = ProcurementEngine.createPurchaseRequest(
      store: store,
      branchId: resolvedBranchId,
      supplierId: quotation.sellerBusinessId,
      items: orderItems,
      notes:
          'Marketplace RFQ ${quotation.rfqId} | Quote ${quotation.quotationId} | Seller: ${quotation.sellerName} | Terms: ${quotation.paymentTerms}',
    );
    _convertedQuotationToReqId[quotation.quotationId] = req.id;
    await AuditLogService.record(
      actorRole: store.isOwnerRole ? 'BOSS' : 'BUYER_STAFF',
      actorName: store.loggedInUserName.isNotEmpty
          ? store.loggedInUserName
          : buyerBiz.bossName,
      businessId: buyerBiz.id,
      action: 'MARKETPLACE_QUOTATION_CONVERTED',
      details:
          'Converted Quotation ${quotation.quotationId} (RFQ ${quotation.rfqId}) from ${quotation.sellerName} into Purchase Request ${req.id} (${quotation.currencyCode} ${quotation.totalAmount.toStringAsFixed(2)}).',
    );
    return MarketplaceProcurementConversionResult(
      success: true,
      requisition: req,
      message:
          'Purchase Request ${req.id} created from Quotation ${quotation.quotationId}.',
    );
  }
}
