import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/customer_marketplace_models.dart';
import 'package:tmg_app/services/marketplace/customer_marketplace_service.dart';

void main() {
  group('Phase 4 (P0-009 & P0-010): Marketplace Default Unverified Order & Stock Rollback', () {
    test('P0-009: Default checkout creates pending unpaid order rather than auto-confirming', () {
      final svc = CustomerMarketplaceService();
      final reg = svc.registerCustomer(
        fullName: 'Layla Al-Mahmoud',
        phone: '+97455110022',
        email: 'layla@example.qa',
        plainPin: '492817',
        deliveryAddress: 'West Bay, Doha',
      );
      final customer = reg.account!;
      svc.verifyCustomerEmail(
        customerId: customer.customerId,
        code: reg.verificationCode!,
      );

      final biz = BusinessModel(
        id: 'biz_mkt_qar',
        businessName: 'Doha Gourmet Market',
        bossName: 'Director Amina',
        phone: '+97444001122',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
        currencyCode: 'QAR',
        isDemo: false,
        lifecycleState: WorkspaceLifecycleState.active,
      );

      final item = CatalogItemModel(
        id: 'item_dates_01',
        businessId: biz.id,
        branchId: 'MAIN',
        name: 'Premium Medjool Dates 1kg',
        category: 'Grocery',
        costPriceUGX: 30,
        sellingPriceUGX: 55,
        stockQty: 12,
        reorderLevel: 3,
        trackStock: true,
        isPublishedToMarketplace: true,
      );

      svc.addToCustomerCart(
        customerId: customer.customerId,
        business: biz,
        item: item,
        quantity: 2,
      );

      final res = svc.checkoutCustomerOrder(
        customerId: customer.customerId,
        business: biz,
        catalogItems: [item],
        deliveryAddress: 'West Bay, Doha',
      );

      expect(res.success, isTrue);
      expect(res.order!.paymentVerified, isFalse);
      expect(res.order!.status, CustomerOrderStatus.pending);
      expect(item.stockQty, 10);
    });

    test('P0-010: Persistence failure rolls back deducted stock and preserves cart', () {
      final svc = CustomerMarketplaceService();
      final reg = svc.registerCustomer(
        fullName: 'Omar Al-Sulaiti',
        phone: '+97455223344',
        email: 'omar@example.qa',
        plainPin: '583920',
        deliveryAddress: 'Lusail Marina, Doha',
      );
      final customer = reg.account!;
      svc.verifyCustomerEmail(
        customerId: customer.customerId,
        code: reg.verificationCode!,
      );

      final biz = BusinessModel(
        id: 'biz_mkt_qar_2',
        businessName: 'Lusail Electronics',
        bossName: 'Director Amina',
        phone: '+97444001122',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
        currencyCode: 'QAR',
        isDemo: false,
        lifecycleState: WorkspaceLifecycleState.active,
      );

      final item = CatalogItemModel(
        id: 'item_router_01',
        businessId: biz.id,
        branchId: 'MAIN',
        name: 'Wi-Fi 7 Mesh Router',
        category: 'Electronics',
        costPriceUGX: 400,
        sellingPriceUGX: 650,
        stockQty: 5,
        reorderLevel: 2,
        trackStock: true,
        isPublishedToMarketplace: true,
      );

      svc.addToCustomerCart(
        customerId: customer.customerId,
        business: biz,
        item: item,
        quantity: 2,
      );

      final failedRes = svc.checkoutCustomerOrder(
        customerId: customer.customerId,
        business: biz,
        catalogItems: [item],
        deliveryAddress: 'Lusail Marina, Doha',
        paymentVerified: true,
        verifiedPaymentReference: 'QPAY-887766',
        onCommitOrder: (_) {
          throw StateError('Simulated durable storage failure');
        },
      );

      expect(failedRes.success, isFalse);
      expect(failedRes.error, contains('reserved stock restored'));
      expect(item.stockQty, 5);
      expect(svc.cartForCustomer(customer.customerId).single.quantity, 2);
    });
  });
}
