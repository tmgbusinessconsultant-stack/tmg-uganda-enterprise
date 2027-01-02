import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/platform_v2/models/marketplace_quotation.dart';
import 'package:tmg_app/features/platform_v2/services/marketplace_procurement_bridge.dart';
import 'package:tmg_app/features/platform_v2/services/marketplace_rfq_policy.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  setUp(() {
    ProcurementEngine.clearForTest();
    MarketplaceProcurementBridge.clearForTest();
  });

  TmgStore makeBuyerStore() {
    final store = TmgStore();
    store.businesses.add(
      BusinessModel(
        id: 'buyer_enterprise_1',
        bossName: 'Buyer Boss',
        phone: '+256700000001',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        currencyCode: 'UGX',
        branches: [
          BranchModel(
            id: 'buyer_main_branch',
            name: 'Main Branch',
            openTime: '08:00',
            closeTime: '20:00',
            workers: const [],
          ),
        ],
      ),
    );
    store.activeBusinessId = 'buyer_enterprise_1';
    return store;
  }

  MarketplaceQuotation makeQuotation({
    required String buyerBusinessId,
    String sellerBusinessId = 'seller_biz_99',
    String status = MarketplaceRfqPolicy.statusAccepted,
    double totalAmount = 115000,
    DateTime? validUntil,
  }) {
    return MarketplaceQuotation(
      quotationId: 'QUOT-1001',
      rfqId: 'RFQ-5001',
      sellerBusinessId: sellerBusinessId,
      sellerName: 'Kampala Industrial Supplies',
      buyerBusinessId: buyerBusinessId,
      buyerName: 'Buyer Enterprise Ltd',
      currencyCode: 'UGX',
      lineItems: const [
        MarketplaceQuotationLineItem(
          productId: 'p1',
          productName: 'Industrial Generator Oil 20L',
          quantity: 2,
          unitLabel: 'jerrycan',
          unitPrice: 50000,
        ),
      ],
      subtotal: 100000,
      taxAmount: 10000,
      deliveryFee: 5000,
      totalAmount: totalAmount,
      status: status,
      validUntil: validUntil ?? DateTime.now().add(const Duration(days: 5)),
      createdAt: DateTime.now(),
    );
  }

  group('Phase 5 & 6: Structured Quotations & ProcurementEngine Bridge', () {
    test('Detects mismatched mathematical totals in structured quotation', () {
      final badQuote = makeQuotation(
        buyerBusinessId: 'buyer_1',
        totalAmount: 999999,
      );
      expect(badQuote.validateCommercialIntegrity(), isNotNull);
    });

    test('Blocks seller from converting their own quotation', () async {
      final store = makeBuyerStore();
      final sellerBizId = store.activeBusiness.id;
      final quote = makeQuotation(
        buyerBusinessId: sellerBizId,
        sellerBusinessId: sellerBizId,
      );
      final res = await MarketplaceProcurementBridge.convertAcceptedQuotation(
        store: store,
        quotation: quote,
        branchId: '',
        currentUserUid: 'uid_seller',
      );
      expect(res.success, isFalse);
      expect(ProcurementEngine.requisitionsForBusiness(sellerBizId), isEmpty);
    });

    test('Converts accepted quotation into ProcurementRequisition and prevents duplicates', () async {
      final store = makeBuyerStore();
      final buyerBizId = store.activeBusiness.id;
      final quote = makeQuotation(
        buyerBusinessId: buyerBizId,
        sellerBusinessId: 'verified_seller_88',
        status: MarketplaceRfqPolicy.statusAccepted,
      );
      final first = await MarketplaceProcurementBridge.convertAcceptedQuotation(
        store: store,
        quotation: quote,
        branchId: '',
        currentUserUid: 'uid_buyer',
      );
      expect(first.success, isTrue, reason: first.message);
      expect(first.wasAlreadyConverted, isFalse);
      expect(first.requisition, isNotNull);
      expect(first.requisition!.totalAmount, 115000);
      // Second conversion attempt must be idempotent
      final second =
          await MarketplaceProcurementBridge.convertAcceptedQuotation(
            store: store,
            quotation: quote,
            branchId: '',
            currentUserUid: 'uid_buyer',
          );
      expect(second.success, isTrue);
      expect(second.wasAlreadyConverted, isTrue);
      expect(second.requisition!.id, first.requisition!.id);
      expect(ProcurementEngine.requisitionsForBusiness(buyerBizId).length, 1);
    });
  });
}
