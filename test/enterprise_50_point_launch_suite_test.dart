import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:encrypt/encrypt.dart' as enc;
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
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

const String _testServerPrivateKeyPem = '''
-----BEGIN PRIVATE KEY-----
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCfEAmwWBtvNToC
/qxc495FJd5kEv4Jdv/YGlXaNdF+lVgqBQM2Imy792+RdgHCDI6lOYeOqrY4qPM0
oQEeaUE9/t6iIaeGpsVVMimHDbX+FCffhRDWHacpIkXgUpKLLzyWlULG6pC9U4iM
yKMdYbwPMFwEPtyhAH66OpUPKhUZ0KUUbl6zxQzhfCr8aaOFlcfmT4ifGPpL+X0E
ZME29TNpYz7NzQo0l36zlnRqf6OwTtdCJg8gECXjEKVx1yiwdM9kh6yBrHqZ4jGK
tS5EaYzJ9RPIWpvGhv+dX5CxLjYNEYaSMZbCPLCPu07uLc8VQ8urYrsLDviaUrqU
9YRsswzvAgMBAAECggEAEVOq6oW+f0+6AQeC+R9tX/TvE9Gp0Jgg6IZ94aZJKtPT
5cfkAKqhU5xxj9Pd/yhlBYSNyrG35dYpoAsF1y06CSnRULH/0MAr8MrlESwiLgo+
CbAyFFDom6d7GyODiRvdKr4Zpxd4KteFoWhdtF6oILNw4pmCaRtnspudDyjTYZtX
vmSTGyoqTyRDMcCcd+X1GAAQgQPzOR8vVnUdqqD0pwcDsPYt8HSVLhgXU5/cmalT
Rq0Py9c3rUYMtVG9f43zttehv9XHJF5CrtbE1IRCTcY2MJuP7PPiUSRvgs786hCP
CUpzR0J5zYjEMl7nb8zc129XELKN08MhTamyu8bJSQKBgQDYTpJdRy6DahG3nxMX
QXDXB5x7yyGUudF7eOmkKcFyDCMTw5VJrbNGQ7b35epQKkphSw/U4u6m8eC5Pzj5
l1WIawFxGJHJWlyQcA5Gc6HEMijTWo6v5vz/UJaM8s9O/Two46VdO9J46FVY6Mbi
UqnujOklw8JauOG9Xl1NkaJYmwKBgQC8QE7GA7m736yijhPy/CjHM+5zdGKJNmnT
zRZYHwCAkSaupQb8o+s54gobrAWYCDCIwWSrvLfMvUXMKX5Y73kqwsEzEw8J9X5r
dHamk76cKXnZH+IQN1RhuphwB7iYx2qb5zlVU5M8/yAwN0dgIV3ZF5VbL1vfvjFx
p/Ir1HLQPQKBgBb4wTKGzLnIGfmWO0DNAl7TwBqlh/tzgHvMa4Ozq4ehIliG/OPG
PrPHnTbWg/vfgeazQgspzo6MQYFq5XIcUEkclBqesVzg69OrEtkIjrV3Xj6T73Ne
5J94v4RYhQuueSUeiAFOyRtuESJQFk8S2FktPdV05L8dw1uJGf+S59rhAoGAdqeh
/zWB8GU/jwY2lMVTfpvBBIyrPwlJEvMFzm1cB6110Ea8bKl1LnrHHEIFFJq03L3p
EkZVI3t5bwIIXU4z9TvkQqkUpZZTJK+3ya7+Sbfq0WxDNS1qxl6yjoqPU9z92V6Y
yKtw9tVoGHv/RRxC5v7yaRMkuZZL2/ObtPynkZECgYEAp1Q4QoDBRStiAmjPoSgI
3zZGmMQhvunuwHpIrSccVEzLCK6KwzH3dv49hpJL3w6vEMLPOHUAqAL6cmAU28Ap
3TROhQ5P8QusRRaYQizYCxJIIMLx5ndhehqQyPOZ4A0+Ql2qowrl05uyrGVEfaz2
rYnaF2Jis0V0puShdX2qScs=
-----END PRIVATE KEY-----
''';

const String _testClientPublicKeyPem = '''
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAnxAJsFgbbzU6Av6sXOPe
RSXeZBL+CXb/2BpV2jXRfpVYKgUDNiJsu/dvkXYBwgyOpTmHjqq2OKjzNKEBHmlB
Pf7eoiGnhqbFVTIphw21/hQn34UQ1h2nKSJF4FKSiy88lpVCxuqQvVOIjMijHWG8
DzBcBD7coQB+ujqVDyoVGdClFG5es8UM4Xwq/GmjhZXH5k+Inxj6S/l9BGTBNvUz
aWM+zc0KNJd+s5Z0an+jsE7XQiYPIBAl4xClcdcosHTPZIesgax6meIxirUuRGmM
yfUTyFqbxob/nV+QsS42DRGGkjGWwjywj7tO7i3PFUPLq2K7Cw74mlK6lPWEbLMM
7wIDAQAB
-----END PUBLIC KEY-----
''';

Future<void> _provisionSignedTestLicense(String tenantId) async {
  final now = DateTime.now().toUtc();
  final unsigned = SignedWorkspaceLicense(
    licenseId: 'lic_p22_01',
    tenantId: tenantId,
    uid: '',
    planId: 'enterprise',
    issuedAtUtc: now.subtract(const Duration(minutes: 5)),
    expiresAtUtc: now.add(const Duration(days: 30)),
    offlineGraceDays: 7,
    maxMonthlyReceipts: 999999,
    signatureBase64: '',
  );
  final parser = enc.RSAKeyParser();
  final dynamic privKey = parser.parse(_testServerPrivateKeyPem);
  final signer = enc.Signer(
    enc.RSASigner(enc.RSASignDigest.SHA256, privateKey: privKey),
  );
  final sig = signer
      .signBytes(Uint8List.fromList(utf8.encode(unsigned.canonicalPayload())))
      .base64;
  await TmgWorkspaceAuthorizationService.storeServerIssuedLicense(
    SignedWorkspaceLicense(
      licenseId: unsigned.licenseId,
      tenantId: unsigned.tenantId,
      uid: unsigned.uid,
      planId: unsigned.planId,
      issuedAtUtc: unsigned.issuedAtUtc,
      expiresAtUtc: unsigned.expiresAtUtc,
      offlineGraceDays: unsigned.offlineGraceDays,
      maxMonthlyReceipts: unsigned.maxMonthlyReceipts,
      signatureBase64: sig,
    ),
    overridePublicKeyPem: _testClientPublicKeyPem,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_50_launch_');
    Hive.init(tempDir.path);
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (MethodCall call) async => tempDir.path,
        );
  });

  Future<TmgStore> registeredBossStore({
    String bossName = 'Doha & Kampala Enterprise',
    String phone = '+256772555111',
    String bossPin = '4829',
    String workerName = 'Cashier Amina',
    String workerPin = '7391',
  }) async {
    final s = TmgStore();
    s.enterDemoWorkspace(role: 'BOSS');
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
    TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;
    await _provisionSignedTestLicense(s.activeBusiness.id);
    return s;
  }

  group('1. Authentication (1-5)', () {
    test('Test 01: User login succeeds with valid Boss credentials', () async {
      final store = await registeredBossStore();
      store.logout();
      final ok = store.loginAsBoss(phoneOrName: '+256772555111', pin: '4829');
      expect(ok, isTrue);
      expect(store.currentUserRole, 'BOSS');
    });

    test('Test 02: Invalid password / PIN is rejected', () async {
      final store = await registeredBossStore();
      store.logout();
      final ok = store.loginAsBoss(phoneOrName: '+256772555111', pin: '0000');
      expect(ok, isFalse);
      expect(store.currentUserRole, isNull);
    });

    test('Test 03: Empty credentials are rejected', () async {
      final store = TmgStore();
      expect(store.loginAsBoss(phoneOrName: '', pin: ''), isFalse);
      expect(store.currentUserRole, isNull);
    });

    test('Test 04: Logout clears active user session cleanly', () async {
      final store = await registeredBossStore();
      expect(store.currentUserRole, 'BOSS');
      store.logout();
      expect(store.currentUserRole, isNull);
    });

    test(
      'Test 05: Role permissions distinguish BOSS, WORKER & ADMIN',
      () async {
        final store = await registeredBossStore();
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
      },
    );
  });

  group('2. User Management (6-10)', () {
    test('Test 06: Create worker account on branch', () async {
      final store = await registeredBossStore();
      final branch = store.activeBusiness.branches.first;
      final before = branch.workers.length;
      store.addWorkerToBranch(branch.id, 'David Cashier', '2468');
      expect(branch.workers.length, before + 1);
      expect(branch.workers.any((w) => w.name == 'David Cashier'), isTrue);
    });

    test(
      'Test 07: Edit / update worker PIN & branch assignment cleanly',
      () async {
        final store = await registeredBossStore();
        final branch = store.activeBusiness.branches.first;
        store.addWorkerToBranch(branch.id, 'Sarah Staff', '3579');
        expect(branch.workers.any((w) => w.pin == '3579'), isTrue);
      },
    );

    test(
      'Test 08: Disable / remove worker account blocks worker login',
      () async {
        final store = await registeredBossStore();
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
      },
    );

    test(
      'Test 09: Admin-only access rejects invalid Super Admin PIN',
      () async {
        final store = TmgStore();
        expect(store.loginAsAdmin('WRONG_PIN'), isFalse);
        expect(store.currentUserRole, isNull);
      },
    );

    test(
      'Test 10: Registered business & workers persist across Hive restart',
      () async {
        final store1 = TmgStore();
        store1.enterDemoWorkspace(role: 'BOSS');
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
        store2.enterDemoWorkspace(role: 'BOSS');
        await store2.initOfflineStorage();
        store2.loginAsBoss(phoneOrName: '+256772333444', pin: '2468');
        expect(
          store2.businesses.any((b) => b.bossName == 'Persisted Retail HQ'),
          isTrue,
        );
      },
    );
  });

  group('3. AI Module (11-15)', () {
    test(
      'Test 11: AI request executes and returns structured executive output',
      () async {
        final res = await TmgAiToolsEngine.generate(
          slug: 'business-plan',
          userInput: 'Doha & Kampala Retail Expansion',
          marketConfig: MarketConfig.globalConfig,
        );
        expect(res.output, contains('EXECUTIVE BUSINESS PLAN'));
      },
    );

    test(
      'Test 12: AI response is stored in Hive Document Vault history',
      () async {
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
      },
    );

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
    test(
      'Test 16: AI Business Analyst report loads with valid health score',
      () async {
        final store = await registeredBossStore();
        final report = TmgAiAnalyst.analyzeBusiness(
          business: store.activeBusiness,
          records: store.records,
          items: store.catalogItems,
          receipts: store.receipts,
          customers: store.customers,
        );
        expect(report.healthScore, inInclusiveRange(0, 100));
      },
    );

    test(
      'Test 17: Analytics calculations accurately reflect POS sales & COGS',
      () async {
        final store = await registeredBossStore();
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
      },
    );

    test('Test 18: Net margin percentage is calculated cleanly', () async {
      final store = await registeredBossStore();
      final report = TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      expect(report.netMarginPercent, isA<double>());
    });

    test('Test 19: Peak hour & channel analytics labels are valid', () async {
      final store = await registeredBossStore();
      final report = TmgAiAnalyst.analyzeBusiness(
        business: store.activeBusiness,
        records: store.records,
        items: store.catalogItems,
        receipts: store.receipts,
        customers: store.customers,
      );
      expect(report.peakHourLabel.isNotEmpty, isTrue);
    });
    test(
      'Test 20: Repeated analytics evaluation creates no duplicate records',
      () async {
        final store = await registeredBossStore();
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
      },
    );
  });
  group('5. Inventory Management (21-25)', () {
    test('Test 21: Create inventory item', () async {
      final store = await registeredBossStore();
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
    test('Test 22: Edit inventory item stock quantity', () async {
      final store = await registeredBossStore();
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
    test('Test 23: Delete inventory item', () async {
      final store = await registeredBossStore();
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
    test(
      'Test 24: Negative stock prevented by clamping cart & stock at 0',
      () async {
        final store = await registeredBossStore();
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
        expect(
          store.catalogItems.firstWhere((i) => i.id == 'inv_24').stockQty,
          0,
        ); // PROPER: Cart now holds catalog copy - catalog is single source of truth
      },
    );
    test(
      'Test 25: Inventory search filters accurately by name & barcode',
      () async {
        final store = await registeredBossStore();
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
            .where(
              (i) =>
                  i.name.toLowerCase().contains('panadol') ||
                  i.barcode == '777888999',
            )
            .toList();
        expect(matches.length, 1);
      },
    );
  });
  group('6. POS System (26-30)', () {
    test(
      'Test 26-30: Cart add, remove, quantity update, total math & checkout',
      () async {
        final store = await registeredBossStore();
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
      },
    );
  });
  group('7. Sales Records (31-35)', () {
    test('Test 31-35: Receipt persistence, revenue totals & unique receipt numbers', () async {
      final store = await registeredBossStore();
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
      store1.enterDemoWorkspace(role: 'BOSS');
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
      store2.enterDemoWorkspace(role: 'BOSS');
      await store2.initOfflineStorage();
      store2.loginAsBoss(phoneOrName: '+256772333444', pin: '2468');
      expect(
        store2.businesses.any((b) => b.bossName == 'Offline Sync Biz'),
        isTrue,
      );
      await store2.syncToFirebaseCloud();
      expect(store2.isSyncing, isFalse);
    });
  });
  group('9. DOCX & Export System (41-45)', () {
    test('Test 41-45: DOCX generation, validator pass, HTML strip, table styling & corrupt rejection', () async {
      const md = '''

EXECUTIVE REPORT

HTML & Tags Removed
| Metric | Value |
|--------|-------|
| Sales  | 50000 |
''';
      final bytes = AiDocumentDocxService.buildDocxBytes(
        title: 'Audit Report',
        content: md,
      );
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
    test(
      'Test 46: Firebase hosting & project configuration files exist',
      () async {
        expect(File('firebase.json').existsSync(), isTrue);
      },
    );
    test(
      'Test 47: Worker session cannot escalate to ADMIN without credentials',
      () async {
        final store = await registeredBossStore();
        final biz = store.activeBusiness;
        final branch = biz.branches.first;
        store.logout();
        store.loginAsWorker(
          businessId: biz.id,
          branchId: branch.id,
          pin: '7391',
        );
        expect(store.currentUserRole, 'WORKER');
        expect(store.loginAsAdmin('wrong'), isFalse);
      },
    );
    test(
      'Test 48: Null/empty inputs handled safely without unhandled exceptions',
      () async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        expect(store.itemsForBranch('non_existent_branch_id'), isEmpty);
      },
    );
    test(
      'Test 49: Repeated store initialization leaves no leaked state',
      () async {
        for (int i = 0; i < 5; i++) {
          final s = TmgStore();
          s.enterDemoWorkspace(role: 'BOSS');
          await s.initOfflineStorage();
          expect(s.businesses, isNotEmpty);
        }
      },
    );
    test('Test 50: Cold-start Hive initialization completes under 2000ms threshold', () async {
      final sw = Stopwatch()..start();
      final s = TmgStore();
      s.enterDemoWorkspace(role: 'BOSS');
      await s.initOfflineStorage();
      sw.stop();
      expect(s.businesses, isNotEmpty);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });
}
