import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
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

Future<void> _issueValidPosLicense(String tenantId) async {
  final now = DateTime.now().toUtc();
  final unsigned = SignedWorkspaceLicense(
    licenseId: 'lic_pos_mod_01',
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
  TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;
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

TmgStore _createPosTestStore({String? role = 'BOSS'}) {
  final store = TmgStore();
  final biz = BusinessModel(
    id: 'biz_pos_mod_01',
    businessName: 'Lusail POS Flagship',
    businessType: BusinessType.retail,
    planName: 'Enterprise',
    bossName: 'Executive Owner',
    phone: '+97470454450',
    currencyCode: 'QAR',
    monthlyFeeUGX: 150000,
    amountPaidUGX: 150000,
    branches: [
      BranchModel(
        id: 'br_pos_1',
        name: 'Doha Main Counter',
        openTime: '08:00',
        closeTime: '22:00',
        workers: [
          WorkerModel(
            id: 'w_cashier_1',
            name: 'Amina Cashier',
            branchId: 'br_pos_1',
            pin: '4729',
            role: 'WORKER',
          ),
        ],
      ),
    ],
  );
  store.businesses
    ..clear()
    ..add(biz);
  store.activeBusinessId = biz.id;
  store.currentUserRole = role;
  store.loggedInUserName = role == 'WORKER'
      ? 'Amina Cashier'
      : 'Executive Owner';
  store.autoShowReceiptAfterSale = false;
  store.addCatalogItem(
    CatalogItemModel(
      id: 'itm_pos_mod_1',
      businessId: biz.id,
      branchId: 'br_pos_1',
      name: 'Enterprise Thermal Printer',
      category: 'Hardware',
      costPriceUGX: 250,
      sellingPriceUGX: 400,
      currencyCode: 'QAR',
      trackStock: true,
      stockQty: 15,
    ),
  );
  return store;
}

Future<void> _unlockTerminal(WidgetTester tester, String pin) async {
  final pinField = find.byKey(const Key('pos_unlock_pin_field'));
  final unlockButton = find.byKey(const Key('pos_unlock_button'));
  expect(pinField, findsOneWidget);
  expect(unlockButton, findsOneWidget);

  await tester.enterText(pinField, pin);
  await tester.pump();
  await tester.tap(unlockButton);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));

  expect(
    find.byKey(const Key('pos_unlock_pin_field')),
    findsNothing,
    reason: 'POS terminal must unlock with valid credentials.',
  );
}

void main() {
  late Directory hiveTempDir;

  setUpAll(() async {
    hiveTempDir = Directory.systemTemp.createTempSync('tmg_pos_mod_');
    Hive.init(hiveTempDir.path);
  });

  setUp(() {
    TmgWorkspaceAuthorizationService.resetStateForTesting();
    TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;
  });

  tearDown(() {
    TmgWorkspaceAuthorizationService.resetStateForTesting();
  });

  tearDownAll(() {
    try {
      if (hiveTempDir.existsSync()) {
        hiveTempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  testWidgets(
    '1. P0 Security: Guest (null role) & WORKER cannot access Brand Wording or Delivery Center',
    (tester) async {
      for (final role in [null, 'WORKER']) {
        final store = _createPosTestStore(role: role);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PosReceiptsAndCustomersSheet(
                store: store,
                branchId: 'br_pos_1',
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Brand Wording'), findsNothing);
        expect(find.text('Delivery Center'), findsNothing);
      }
    },
  );

  testWidgets(
    '2. P0 Checkout Failure Handling: Invalid PIN rejected & unlicensed checkout preserves cart',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _createPosTestStore(role: 'BOSS');
      store.addToCart(store.itemsForBranch('br_pos_1').first, 2);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkerTerminalScreen(store: store)),
        ),
      );
      await tester.pump();

      // Invalid PIN must keep terminal locked
      await tester.enterText(
        find.byKey(const Key('pos_unlock_pin_field')),
        '0000',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('pos_unlock_button')));
      await tester.pump();
      expect(find.byKey(const Key('pos_unlock_pin_field')), findsOneWidget);

      // Valid PIN unlocks terminal
      await _unlockTerminal(tester, '4729');

      final checkoutBtn = find.byKey(const Key('pos_complete_sale_button'));
      expect(checkoutBtn, findsOneWidget);
      final button = tester.widget<ElevatedButton>(checkoutBtn);
      expect(button.onPressed, isNotNull);

      // Unlicensed checkout must be rejected and preserve cart items
      expect(
        store.checkoutCartWithReceipt(
          branchId: 'br_pos_1',
          workerName: 'Amina Cashier',
        ),
        isNull,
      );
      expect(store.receiptsForBranch('br_pos_1').length, 0);
      expect(store.cart.length, 1);
      expect(store.cart.first.quantity, 2);
    },
  );

  testWidgets(
    '3. P0/P1 Licensed Sale: Completes checkout, deducts stock, and prevents double-click duplicate receipts',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _createPosTestStore(role: 'BOSS');
      await tester.runAsync(
        () => _issueValidPosLicense(store.activeBusiness.id),
      );
      store.addToCart(store.itemsForBranch('br_pos_1').first, 2);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkerTerminalScreen(store: store)),
        ),
      );
      await tester.pump();
      await _unlockTerminal(tester, '4729');

      final checkoutBtn = find.byKey(const Key('pos_complete_sale_button'));
      expect(checkoutBtn, findsOneWidget);
      expect(find.textContaining('TOTAL TO PAY:'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(checkoutBtn).onPressed, isNotNull);

      final verticalListScrollable = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.vertical,
        ),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        checkoutBtn,
        300,
        scrollable: verticalListScrollable.first,
      );

      await tester.pump();
      await tester.tap(checkoutBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(store.cart, isEmpty);

      // Second attempt on empty cart must be blocked and checkout button disabled automatically
      expect(checkoutBtn, findsNothing);
      expect(
        store.checkoutCartWithReceipt(
          branchId: 'br_pos_1',
          workerName: 'Amina Cashier',
        ),
        isNull,
      );
      expect(store.receiptsForBranch('br_pos_1').length, 1);
      expect(store.itemsForBranch('br_pos_1').first.stockQty, 13);
    },
  );

  for (final size in [
    const Size(360, 800),
    const Size(600, 900),
    const Size(840, 900),
    const Size(1200, 900),
    const Size(800, 400),
  ]) {
    testWidgets(
      '4. Responsive Cashier layout no overflow at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final store = _createPosTestStore(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkerTerminalScreen(store: store)),
          ),
        );
        await tester.pump();
        await _unlockTerminal(tester, '4729');

        expect(find.byIcon(Icons.build_circle_outlined), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
