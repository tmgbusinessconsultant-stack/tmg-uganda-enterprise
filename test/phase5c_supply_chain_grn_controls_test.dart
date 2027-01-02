import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/supplier_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_sc_grn_controls_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  TmgStore seedRegisteredStore() {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Al-Wakra Logistics & Pharmacy',
      bossName: 'Nasser Al-Thani',
      bossPin: '8492',
      phone: '+9745550988',
      type: BusinessType.pharmacy,
      planName: 'Enterprise',
      feeUGX: 0,
      branchName: 'Main Depot',
      openTime: '07:00',
      closeTime: '22:00',
      managerPin: '4829',
      currencyCode: 'QAR',
      countryCode: 'QA',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    store.loginAsBossWithTrustedAuth(businessId: biz.id, authMethod: 'PASSKEY');
    store.addWorkerToBranch(
      biz.branches.first.id,
      'Rashid Cashier',
      '6194',
      role: 'WORKER',
    );
    store.addWorkerToBranch(
      biz.branches.first.id,
      'Layla Procurement',
      '7294',
      role: 'PROCUREMENT_MANAGER',
    );
    return store;
  }

  group('Supply Chain, Procurement, Inventory Valuation & GRN Controls', () {
    test('1. Duplicate cart lines aggregate SKU demand and block overselling & expired items at POS', () {
      final store = TmgStore();
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      store.allCatalogItems.removeWhere((i) => i.businessId == biz.id);
      store.cart.clear();

      final paracetamol = CatalogItemModel(
        id: 'itm_para_01',
        businessId: biz.id,
        branchId: branchId,
        name: 'Paracetamol 500mg',
        sellingPriceUGX: 15.0,
        costPriceUGX: 8.0,
        stockQty: 5,
        trackStock: true,
      );
      final expiredSyrup = CatalogItemModel(
        id: 'itm_exp_01',
        businessId: biz.id,
        branchId: branchId,
        name: 'Cough Syrup Expired',
        sellingPriceUGX: 25.0,
        costPriceUGX: 12.0,
        stockQty: 10,
        trackStock: true,
        expiryDate: DateTime.now().subtract(const Duration(days: 1)),
      );
      expect(store.addCatalogItem(paracetamol), isNull);
      expect(store.addCatalogItem(expiredSyrup), isNull);

      store.addToCart(paracetamol, 3);
      store.cart.add(store.cart.first);
      final receipt = store.checkoutCartWithReceipt(
        branchId: branchId,
        workerName: 'Rashid Cashier',
      );
      expect(receipt, isNull);
      expect(store.lastCheckoutError, contains('Insufficient stock'));
      expect(paracetamol.stockQty, 5);

      store.cart.clear();
      store.addToCart(expiredSyrup, 1);
      final expReceipt = store.checkoutCartWithReceipt(
        branchId: branchId,
        workerName: 'Rashid Cashier',
      );
      expect(expReceipt, isNull);
      expect(store.lastCheckoutError, contains('expired'));
    });

    test('2. Inter-branch transfer rejects non-existent branch IDs and Worker cannot add catalog items or mutate supplier AP', () async {
      final store = seedRegisteredStore();
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;

      final stockItem = CatalogItemModel(
        id: 'itm_box_01',
        businessId: biz.id,
        branchId: branchId,
        name: 'Sterile Gloves Box',
        sellingPriceUGX: 40.0,
        costPriceUGX: 20.0,
        stockQty: 20,
        trackStock: true,
      );
      expect(store.addCatalogItem(stockItem), isNull);

      final badTransfer = store.transferStockBetweenBranches(
        fromBranchId: branchId,
        toBranchId: 'non_existent_branch_999',
        itemId: stockItem.id,
        quantity: 5,
      );
      expect(badTransfer, contains('does not exist'));
      expect(stockItem.stockQty, 20);

      store.logout();
      expect(
        store.loginAsWorker(
          businessId: biz.id,
          branchId: branchId,
          pin: '6194',
        ),
        isTrue,
      );

      final workerAddErr = store.addCatalogItem(
        CatalogItemModel(
          id: 'itm_unauth_01',
          businessId: biz.id,
          branchId: branchId,
          name: 'Unauthorized Item',
          sellingPriceUGX: 10.0,
          costPriceUGX: 5.0,
          stockQty: 5,
        ),
      );
      expect(workerAddErr, isNotNull);

      final sup = SupplierModel(
        id: 'sup_01',
        businessId: biz.id,
        name: 'Gulf Pharma Distributors',
        phone: '+9745550101',
        category: 'Medical',
      );
      store.allSuppliers.add(sup);
      store.recordSupplierPurchaseOrPayment(
        supplierId: sup.id,
        newPurchaseUGX: 500.0,
      );
      expect(sup.totalPurchasedUGX, 0.0);
    });

    test('3. PROCUREMENT_MANAGER approves PR, issues PO, and confirms GRN with mandatory invoice ref and audit trail', () async {
      final store = seedRegisteredStore();
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;

      final sup = SupplierModel(
        id: 'sup_02',
        businessId: biz.id,
        name: 'Doha Medical Supply',
        phone: '+9745550202',
        category: 'Pharmacy',
      );
      store.allSuppliers.add(sup);

      store.logout();
      expect(
        store.loginAsWorker(
          businessId: biz.id,
          branchId: branchId,
          pin: '7294',
        ),
        isTrue,
      );

      final req = ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: branchId,
        supplierId: sup.id,
        items: [
          OrderItem(name: 'Amoxicillin 500mg', qty: 10, expectedPrice: 12.0),
        ],
      );

      expect(
        ProcurementEngine.approveRequisition(
          store: store,
          requisitionId: req.id,
        ),
        isNull,
      );
      final po = ProcurementEngine.issuePurchaseOrder(
        store: store,
        requisitionId: req.id,
      );
      expect(po, isNotNull);

      expect(
        ProcurementEngine.receiveDeliveryAndRestock(
          store: store,
          requisitionId: req.id,
          supplierInvoiceRef: '   ',
        ),
        contains('invoice'),
      );

      expect(
        ProcurementEngine.receiveDeliveryAndRestock(
          store: store,
          requisitionId: req.id,
          supplierInvoiceRef: 'INV-DMS-2027-44',
        ),
        isNull,
      );
      final stocked = store.allCatalogItems.firstWhere(
        (c) => c.name == 'Amoxicillin 500mg',
      );
      expect(stocked.stockQty, 10);

      final logs = await AuditLogService.recentLogs(businessId: biz.id);
      expect(
        logs.any((l) => l.action == 'PROCUREMENT_DELIVERY_RECEIVED'),
        isTrue,
      );
    });
  });
}
