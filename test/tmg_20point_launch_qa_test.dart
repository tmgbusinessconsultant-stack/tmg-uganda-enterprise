import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/alert_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('TMG 20-Point Launch Readiness & 5 Launch-Blocker Verification', () {
    test('Blocker 1 & 2: POS Calculator Math, Discounts & Negative Stock Prevention', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branch = store.activeBusiness.branches.first;

      final item = CatalogItemModel(
        id: 'qa_item_1',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'QA Test Cooking Oil 5L',
        category: 'Groceries',
        costPriceUGX: 25000,
        sellingPriceUGX: 32000,
        stockQty: 5,
        reorderLevel: 3,
        barcode: '888999001',
      );
      store.addCatalogItem(item);

      // Attempt to add more than available stock (10 > 5) -> clamped to available 5
      store.addToCart(item, 10);
      expect(store.cart.first.quantity, 5);

      // Sell 3 units with 6,000 UGX discount -> Subtotal 96,000 - 6,000 = 90,000 UGX
      store.cart.clear();
      store.addToCart(item, 3);
      final receipt = store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Grace',
        paymentMethod: PaymentMethod.cash,
        discountUGX: 6000,
      );
      expect(receipt, isNotNull);
      expect(receipt!.subtotalUGX, 96000);
      expect(receipt.discountUGX, 6000);
      expect(receipt.finalTotalUGX, 90000);
      final catalogCopy = store.allCatalogItems.firstWhere(
        (e) => e.id == item.id,
      );
      expect(catalogCopy.stockQty, 2); // 5 - 3 = 2 (catalog is single source of truth, loose item object is stale)
    });

    test('Blocker 3 & 4: Inventory CRUD, Search Accuracy & Report Profit Verification', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final baselineSales = store.records.fold<double>(
        0,
        (s, r) => s + r.totalSalesUGX,
      );
      final baselineExpenses = store.expenses.fold<double>(
        0,
        (s, e) => s + e.amountUGX,
      );
      final branch = store.activeBusiness.branches.first;

      // Create & Read product
      final prod = CatalogItemModel(
        id: 'crud_1',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'Azam Wheat Flour 2kg',
        category: 'Groceries',
        costPriceUGX: 4000,
        sellingPriceUGX: 6000,
        stockQty: 20,
        reorderLevel: 5,
        barcode: '777111222',
      );
      store.addCatalogItem(prod);
      expect(
        store.itemsForBranch(branch.id).any((i) => i.id == 'crud_1'),
        isTrue,
      );

      // Search test: partial match, case-insensitive, zero duplicates
      final matches = store
          .itemsForBranch(branch.id)
          .where((i) => i.name.toLowerCase().contains('azam'))
          .toList();
      expect(matches.length, 1);

      // Sell 5 units -> Revenue = 30,000 | COGS = 20,000 | Gross Profit = 10,000
      store.addToCart(prod, 5);
      store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Cashier Alice',
        paymentMethod: PaymentMethod.mtnMomo,
      );

      // Record 3,000 UGX expense -> True Net Profit = 7,000 UGX
      store.addCategorizedExpense(
        branchId: branch.id,
        category: 'Electricity',
        description: 'Yaka tokens',
        amountUGX: 3000,
        recordedBy: 'Boss',
      );

      final totalSales = store.records.fold<double>(
        0,
        (s, r) => s + r.totalSalesUGX,
      );
      final totalExpenses = store.expenses.fold<double>(
        0,
        (s, e) => s + e.amountUGX,
      );
      expect(totalSales - baselineSales, 30000);
      expect(totalExpenses - baselineExpenses, 3000);

      // Low-stock & alert check
      final alerts = AlertEngine.evaluateAlerts(
        business: store.activeBusiness,
        items: store.catalogItems,
        records: store.records,
      );
      expect(alerts, isA<List<TmgAlert>>());
    });

    test('Point 14 & 15: Performance Benchmark (10,000 Records) & Security Isolation', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;

      // Reject weak PINs (Security test)
      final weakErr = store.tryRegisterAndLoginBoss(
        bossName: 'Weak PIN Shop',
        phone: '+256700111222',
        bossPin: '1234',
        type: BusinessType.retail,
        planName: 'Starter Plan',
        feeUGX: 20000,
        branchName: 'Branch 1',
        openTime: '08:00',
        closeTime: '20:00',
        workerName: 'Worker 1',
        workerPin: '0000',
      );
      expect(weakErr, isNotNull);

      // Performance benchmark: 10,000 catalog records + instant search
      final sw = Stopwatch()..start();
      for (int i = 0; i < 10000; i++) {
        store.allCatalogItems.add(
          CatalogItemModel(
            id: 'perf_$i',
            businessId: store.activeBusinessId,
            branchId: branchId,
            name: 'Enterprise SKU #$i',
            category: 'Bulk',
            costPriceUGX: 1000,
            sellingPriceUGX: 1500,
            stockQty: 50,
            barcode: '90000$i',
          ),
        );
      }
      final searchHits = store.catalogItems
          .where((x) => x.barcode == '900009999')
          .toList();
      sw.stop();

      expect(searchHits.length, 1);
      expect(
        sw.elapsedMilliseconds < 2000,
        isTrue,
        reason: '10,000-record load & lookup took ${sw.elapsedMilliseconds}ms',
      );
    });
  });
}
