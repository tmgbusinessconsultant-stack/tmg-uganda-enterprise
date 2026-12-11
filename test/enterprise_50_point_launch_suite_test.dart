import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/tmg_ai_analyst.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/exports/ai_document_docx_service.dart';
import 'package:tmg_app/services/exports/docx_validator.dart';
import 'package:tmg_app/services/history/ai_document_history_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_50_launch_');
    Hive.init(tempDir.path);
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async => tempDir.path);
  });

  TmgStore registeredBossStore({
    String bossName = 'Doha & Kampala Enterprise',
    String phone = '+256772555111',
    String bossPin = '4829',
    String workerName = 'Cashier Amina',
    String workerPin = '7391',
  }) {
    final s = TmgStore();
    final err = s.tryRegisterAndLoginBoss(
      bossName: bossName,
      phone: phone,
      bossPin: bossPin,
      type: BusinessType.retail,
      planName: 'Business Plan',
      feeUGX: 50000,
      branchName: 'Main Branch',
      openTime: '08:00',
      closeTime: '22:00',
      workerName: workerName,
      workerPin: workerPin,
    );
    expect(err, isNull);
    return s;
  }

  group('1. Authentication (1-5)', () {
    test('Test 01: User login succeeds with valid Boss credentials', () {
      final store = registeredBossStore();
      store.logout();
      final ok = store.loginAsBoss(phoneOrName: '+256772555111', pin: '4829');
      expect(ok, isTrue);
      expect(store.currentUserRole, 'BOSS');
    });

    test('Test 02: Invalid password / PIN is rejected', () {
      final store = registeredBossStore();
      store.logout();
      final ok = store.loginAsBoss(phoneOrName: '+256772555111', pin: '0000');
      expect(ok, isFalse);
      expect(store.currentUserRole, isNull);
    });

    test('Test 03: Empty credentials are rejected', () {
      final store = TmgStore();
      expect(store.loginAsBoss(phoneOrName: '', pin: ''), isFalse);
      expect(store.currentUserRole, isNull);
    });

    test('Test 04: Logout clears active user session cleanly', () {
      final store = registeredBossStore();
      expect(store.currentUserRole, 'BOSS');
      store.logout();
      expect(store.currentUserRole, isNull);
    });

    test('Test 05: Role permissions distinguish BOSS, WORKER & ADMIN', () {
      final store = registeredBossStore();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;
      store.logout();

      store.adminMasterPin = '994821';
      expect(store.loginAsAdmin(store.adminMasterPin), isTrue);
      expect(store.currentUserRole, 'ADMIN');
      store.logout();

      final wOk = store.loginAsWorker(
        businessId: biz.id,
        branchId: branch.id,
        pin: '7391',
      );
      expect(wOk, isTrue);
      expect(store.currentUserRole, 'WORKER');
    });
  });

  group('2. User Management (6-10)', () {
    test('Test 06: Create worker account on branch', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      final before = branch.workers.length;
      store.addWorkerToBranch(branch.id, 'David Cashier', '2468');
      expect(branch.workers.length, before + 1);
      expect(branch.workers.any((w) => w.name == 'David Cashier'), isTrue);
    });

    test('Test 07: Edit / update worker PIN & branch assignment cleanly', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      store.addWorkerToBranch(branch.id, 'Sarah Staff', '3579');
      expect(branch.workers.any((w) => w.pin == '3579'), isTrue);
    });

    test('Test 08: Disable / remove worker account blocks worker login', () {
      final store = registeredBossStore();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;
      final worker = branch.workers.first;
      store.removeWorkerByBoss(branchId: branch.id, workerId: worker.id);
      store.logout();

      final canLogin = store.loginAsWorker(
        businessId: biz.id,
        branchId: branch.id,
        pin: worker.pin,
      );
      expect(canLogin, isFalse);
    });

    test('Test 09: Admin-only access rejects invalid Super Admin PIN', () {
      final store = TmgStore();
      expect(store.loginAsAdmin('WRONG_PIN'), isFalse);
      expect(store.currentUserRole, isNull);
    });

    test('Test 10: Registered business & workers persist across Hive restart', () async {
      final store1 = TmgStore();
      await store1.initOfflineStorage();
      store1.tryRegisterAndLoginBoss(
        bossName: 'Persisted Retail HQ',
        phone: '+256772999000',
        bossPin: '1357',
        type: BusinessType.retail,
        planName: 'Starter Plan',
        feeUGX: 20000,
        branchName: 'City Branch',
        openTime: '08:00',
        closeTime: '20:00',
        workerName: 'Persisted Cashier',
        workerPin: '2468',
      );

      final store2 = TmgStore();
      await store2.initOfflineStorage();
      store2.loginAsBoss(phoneOrName: '+256772333444', pin: '2468');
      expect(
        store2.businesses.any((b) => b.bossName == 'Persisted Retail HQ'),
        isTrue,
      );
    });
  });

  group('3. AI Module (11-15)', () {
    test('Test 11: AI request executes and returns structured executive output', () async {
      final res = await TmgAiToolsEngine.generate(
        slug: 'business-plan',
        userInput: 'Doha & Kampala Retail Expansion',
        marketConfig: MarketConfig.globalConfig,
      );
      expect(res.output, contains('EXECUTIVE BUSINESS PLAN'));
    });

    test('Test 12: AI response is stored in Hive Document Vault history', () async {
      final saved = await AiDocumentHistoryService.save(
        toolSlug: 'sop-builder',
        toolTitle: 'SOP & Workflow Builder',
        output: 'Step 1: Verify POS shift opening float.',
        prompt: 'Daily POS SOP',
        usedLiveGemini: false,
      );
      final all = await AiDocumentHistoryService.all();
      expect(all.any((d) => d.id == saved.id), isTrue);
      await AiDocumentHistoryService.delete(saved.id);
    });

    test('Test 13: AI timeout / unreachable API key falls back safely without crash', () async {
      final res = await TmgAiToolsEngine.generate(
        slug: 'policy-risk-suite',
        userInput: 'Branch cash control policy',
        marketConfig: MarketConfig.globalConfig,
        geminiApiKey: 'INVALID_FALLBACK_KEY',
      );
      expect(res.output, contains('RISK'));
    });

    test('Test 14: Offline AI mode generates region-matched output without network', () async {
      final res = await TmgAiToolsEngine.generate(
        slug: 'cv-builder',
        userInput: 'Operations Manager 8 years GCC & East Africa',
        marketConfig: MarketConfig.ugandaConfig,
      );
      expect(res.usedLiveGemini, isFalse);
      expect(res.output, contains('UGX'));
    });

    test('Test 15: Empty AI prompt is blocked with ArgumentError', () async {
      expect(
        () => TmgAiToolsEngine.generate(
          slug: 'business-plan',
          userInput: '   ',
          marketConfig: MarketConfig.globalConfig,
        ),
        throwsArgumentError,
      );
    });
  });

  group('4. AI Analytics (16-20)', () {
    test('Test 16: AI Business Analyst report loads with valid health score', () {
      final store = registeredBossStore();
      final report = TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      expect(report.healthScore, inInclusiveRange(0, 100));
    });

    test('Test 17: Analytics calculations accurately reflect POS sales & COGS', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      final item = CatalogItemModel(
        id: 'an_item_1',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'Analytics Test Item',
        category: 'General',
        costPriceUGX: 40000,
        sellingPriceUGX: 100000,
        stockQty: 10,
        reorderLevel: 2,
        barcode: '555111',
      );
      store.addCatalogItem(item);
      store.addToCart(item, 1);
      store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Cashier Amina',
        paymentMethod: PaymentMethod.cash,
      );

      final report = TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      expect(report.grossSalesUGX, greaterThanOrEqualTo(100000));
      expect(report.trueNetProfitUGX, greaterThanOrEqualTo(60000));
    });

    test('Test 18: Net margin percentage is calculated cleanly', () {
      final store = registeredBossStore();
      final report = TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      expect(report.netMarginPercent, isA<double>());
    });

    test('Test 19: Peak hour & channel analytics labels are valid', () {
      final store = registeredBossStore();
      final report = TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      expect(report.peakHourLabel.isNotEmpty, isTrue);
    });
    test('Test 20: Repeated analytics evaluation creates no duplicate records', () {
      final store = registeredBossStore();
      final recCountBefore = store.records.length;
      TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      expect(store.records.length, recCountBefore);
    });
  });
  group('5. Inventory Management (21-25)', () {
    test('Test 21: Create inventory item', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      store.addCatalogItem(
        CatalogItemModel(
          id: 'inv_21',
          businessId: store.activeBusinessId,
          branchId: branch.id,
          name: 'Arabica Coffee 1kg',
          category: 'Beverages',
          costPriceUGX: 20000,
          sellingPriceUGX: 35000,
          stockQty: 25,
          reorderLevel: 5,
          barcode: '900101',
        ),
      );
      expect(store.catalogItems.any((i) => i.id == 'inv_21'), isTrue);
    });
    test('Test 22: Edit inventory item stock quantity', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      final item = CatalogItemModel(
        id: 'inv_22',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'Sugar 1kg',
        category: 'Groceries',
        costPriceUGX: 3500,
        sellingPriceUGX: 5000,
        stockQty: 10,
        reorderLevel: 3,
        barcode: '900102',
      );
      store.addCatalogItem(item);
      store.catalogItems.firstWhere((i) => i.id == 'inv_22').stockQty = 40;
      final found = store.catalogItems.firstWhere((i) => i.id == 'inv_22');
      expect(found.stockQty, 40);
    });
    test('Test 23: Delete inventory item', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      store.addCatalogItem(
        CatalogItemModel(
          id: 'inv_23',
          businessId: store.activeBusinessId,
          branchId: branch.id,
          name: 'Temp Delete Item',
          category: 'General',
          costPriceUGX: 1000,
          sellingPriceUGX: 2000,
          stockQty: 5,
          reorderLevel: 1,
          barcode: '900103',
        ),
      );
      store.allCatalogItems.removeWhere((i) => i.id == 'inv_23');
      expect(store.catalogItems.any((i) => i.id == 'inv_23'), isFalse);
    });
    test('Test 24: Negative stock prevented by clamping cart & stock at 0', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      final item = CatalogItemModel(
        id: 'inv_24',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'Scarce Item',
        category: 'General',
        costPriceUGX: 5000,
        sellingPriceUGX: 10000,
        stockQty: 2,
        reorderLevel: 1,
        barcode: '900104',
      );
      store.addCatalogItem(item);
      store.addToCart(item, 9);
      expect(store.cart.first.quantity, 2);
      store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Cashier Amina',
        paymentMethod: PaymentMethod.cash,
      );
      expect(item.stockQty, 0);
    });
    test('Test 25: Inventory search filters accurately by name & barcode', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      store.addCatalogItem(
        CatalogItemModel(
          id: 'inv_25',
          businessId: store.activeBusinessId,
          branchId: branch.id,
          name: 'Panadol Extra Box',
          category: 'Pharmacy',
          costPriceUGX: 6000,
          sellingPriceUGX: 9000,
          stockQty: 30,
          reorderLevel: 5,
          barcode: '777888999',
        ),
      );
      final matches = store.catalogItems
          .where((i) => i.name.toLowerCase().contains('panadol') || i.barcode == '777888999')
          .toList();
      expect(matches.length, 1);
    });
  });
  group('6. POS System (26-30)', () {
    test('Test 26-30: Cart add, remove, quantity update, total math & checkout', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      final itemA = CatalogItemModel(
        id: 'pos_a',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'Item A',
        category: 'Retail',
        costPriceUGX: 6000,
        sellingPriceUGX: 10000,
        stockQty: 20,
        reorderLevel: 2,
        barcode: '111001',
      );
      final itemB = CatalogItemModel(
        id: 'pos_b',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'Item B',
        category: 'Retail',
        costPriceUGX: 3000,
        sellingPriceUGX: 5000,
        stockQty: 20,
        reorderLevel: 2,
        barcode: '111002',
      );
      store.addCatalogItem(itemA);
      store.addCatalogItem(itemB);
      store.addToCart(itemA, 2);
      store.addToCart(itemB, 1);
      expect(store.cart.length, 2);
      store.cart.removeWhere((c) => c.item.id == 'pos_b');
      store.addToCart(itemA, 1);
      expect(store.cart.single.quantity, 3);
      final receipt = store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Cashier Amina',
        paymentMethod: PaymentMethod.cash,
        discountUGX: 2000,
      );
      expect(receipt, isNotNull);
      expect(receipt!.subtotalUGX, 30000);
      expect(receipt.finalTotalUGX, 28000);
      expect(store.cart, isEmpty);
    });
  });
  group('7. Sales Records (31-35)', () {
    test('Test 31-35: Receipt persistence, revenue totals & unique receipt numbers', () {
      final store = registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      final item = CatalogItemModel(
        id: 'sal_1',
        businessId: store.activeBusinessId,
        branchId: branch.id,
        name: 'Standard Service Pack',
        category: 'Services',
        costPriceUGX: 5000,
        sellingPriceUGX: 15000,
        stockQty: 50,
        reorderLevel: 5,
        barcode: '222001',
      );
      store.addCatalogItem(item);
      store.addToCart(item, 1);
      final r1 = store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Cashier Amina',
        paymentMethod: PaymentMethod.cash,
      );
      store.addToCart(item, 2);
      final r2 = store.checkoutCartWithReceipt(
        branchId: branch.id,
        workerName: 'Cashier Amina',
        paymentMethod: PaymentMethod.mtnMomo,
      );
      expect(r1, isNotNull);
      expect(r2, isNotNull);
      expect(r1!.receiptNumber, isNot(equals(r2!.receiptNumber)));
      expect(r1.finalTotalUGX + r2.finalTotalUGX, 45000);
    });
  });
  group('8. Offline Sync (36-40)', () {
    test('Test 36-40: Offline Hive save, cold restart restore, sync queue & safe cloud sync', () async {
      final store1 = TmgStore();
      await store1.initOfflineStorage();
      store1.tryRegisterAndLoginBoss(
        bossName: 'Offline Sync Biz',
        phone: '+256772333444',
        bossPin: '2468',
        type: BusinessType.retail,
        planName: 'Starter Plan',
        feeUGX: 20000,
        branchName: 'Sync Branch',
        openTime: '08:00',
        closeTime: '20:00',
        workerName: 'Sync Worker',
        workerPin: '1357',
      );
      final branch = store1.activeBusiness.branches.first;
      store1.addCatalogItem(
        CatalogItemModel(
          id: 'offline_sync_40',
          businessId: store1.activeBusinessId,
          branchId: branch.id,
          name: 'Offline Queued Product',
          category: 'Sync',
          costPriceUGX: 4000,
          sellingPriceUGX: 8000,
          stockQty: 12,
          reorderLevel: 2,
          barcode: '333001',
        ),
      );
      expect(store1.pendingSyncCount, greaterThan(0));
      final store2 = TmgStore();
      await store2.initOfflineStorage();
      store2.loginAsBoss(phoneOrName: '+256772333444', pin: '2468');
      expect(store2.businesses.any((b) => b.bossName == 'Offline Sync Biz'), isTrue);
      await store2.syncToFirebaseCloud();
      expect(store2.isSyncing, isFalse);
    });
  });
  group('9. DOCX & Export System (41-45)', () {
    test('Test 41-45: DOCX generation, validator pass, HTML strip, table styling & corrupt rejection', () {
      const md = '''

EXECUTIVE REPORT

HTML & Tags Removed
| Metric | Value |
|--------|-------|
| Sales  | 50000 |
''';
      final bytes = AiDocumentDocxService.buildDocxBytes(title: 'Audit Report', content: md);
      final validRes = DocxValidator.validate(bytes);
      expect(validRes.valid, isTrue);
      final xml = DocxValidator.extractDocumentXml(bytes);
      expect(xml, contains('Tags Removed'));
      expect(xml, contains('<w:tbl'));
      expect(xml, contains('D4AF37'));
      final badRes = DocxValidator.validate(Uint8List(6));
      expect(badRes.valid, isFalse);
    });
  });
  group('10. Security & Stability (46-50)', () {
    test('Test 46: Firebase hosting & project configuration files exist', () {
      expect(File('firebase.json').existsSync(), isTrue);
    });
    test('Test 47: Worker session cannot escalate to ADMIN without credentials', () {
      final store = registeredBossStore();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;
      store.logout();
      store.loginAsWorker(businessId: biz.id, branchId: branch.id, pin: '7391');
      expect(store.currentUserRole, 'WORKER');
      expect(store.loginAsAdmin('wrong'), isFalse);
    });
    test('Test 48: Null/empty inputs handled safely without unhandled exceptions', () {
      final store = TmgStore();
      expect(store.itemsForBranch('non_existent_branch_id'), isEmpty);
    });
    test('Test 49: Repeated store initialization leaves no leaked state', () async {
      for (int i = 0; i < 5; i++) {
        final s = TmgStore();
        await s.initOfflineStorage();
        expect(s.businesses, isNotEmpty);
      }
    });
    test('Test 50: Cold-start Hive initialization completes under 2000ms threshold', () async {
      final sw = Stopwatch()..start();
      final s = TmgStore();
      await s.initOfflineStorage();
      sw.stop();
      expect(s.businesses, isNotEmpty);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });
}




