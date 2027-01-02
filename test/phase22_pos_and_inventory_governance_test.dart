import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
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
  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p22_test_');
    Hive.init(dir.path);
    await Hive.openBox('tmg_signed_licenses_v1');
    TmgWorkspaceAuthorizationService.resetStateForTesting();
    TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
  });

  test('Phase 22 & 23 Governance: POS return quantity/amount caps, PIN refund approval, stock transfer role gate & audit trail', () async {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Lusail Hypermarket',
      bossName: 'Hamad Al-Dosari',
      bossPin: '8492',
      phone: '+97470454450',
      type: BusinessType.retail,
      planName: 'Enterprise Plan',
      feeUGX: 150000,
      initialPaidUGX: 150000,
      currencyCode: 'QAR',
      branchName: 'Branch A',
      openTime: '08:00',
      closeTime: '23:00',
      managerPin: '6193',
    );
    final biz = store.activeBusiness;
    await _provisionSignedTestLicense(biz.id);
    final branchA = biz.branches.first.id;
    const branchB = 'br_branch_b';
    final bizIdx = store.businesses.indexWhere((b) => b.id == biz.id);
    store.businesses[bizIdx] = biz.copyWith(
      amountPaidUGX: 150000,
      branches: [
        ...biz.branches,
        BranchModel(
          id: branchB,
          name: 'Branch B',
          openTime: '08:00',
          closeTime: '23:00',
          workers: const [],
        ),
      ],
    );
    final item = CatalogItemModel(
      id: 'itm_pos_1',
      businessId: biz.id,
      branchId: branchA,
      name: 'Wireless Barcode Scanner',
      category: 'Hardware',
      costPriceUGX: 120.0,
      sellingPriceUGX: 200.0,
      currencyCode: 'QAR',
      trackStock: true,
      stockQty: 10,
      industryAttributes: const {'warrantyMonths': 12},
    );
    store.addCatalogItem(item);
    store.currentUserRole = 'WORKER';
    expect(
      store.transferStockBetweenBranches(
        fromBranchId: branchA,
        toBranchId: branchB,
        itemId: item.id,
        quantity: 3,
      ),
      contains('authorization required'),
    );
    store.currentUserRole = 'BOSS';
    expect(
      store.transferStockBetweenBranches(
        fromBranchId: branchA,
        toBranchId: branchB,
        itemId: item.id,
        quantity: 3,
        note: 'Branch B restock',
      ),
      isNull,
    );
    expect(store.itemsForBranch(branchA).first.stockQty, 7);
    final branchBItem = store.itemsForBranch(branchB).first;
    expect(branchBItem.stockQty, 3);
    expect(branchBItem.industryAttributes['warrantyMonths'], 12);
    store.addToCart(store.itemsForBranch(branchA).first, 2);
    final receipt = store.checkoutCartWithReceipt(
      branchId: branchA,
      workerName: 'Hamad Al-Dosari',
      paymentMethod: PaymentMethod.cash,
    );
    expect(receipt, isNotNull);
    expect(store.itemsForBranch(branchA).first.stockQty, 5);
    expect(
      store.processReceiptReturn(
        receiptId: receipt!.id,
        itemName: 'Wireless Barcode Scanner',
        quantityReturned: 3,
        refundAmountUGX: 200.0,
        isRestockable: true,
      ),
      contains('exceeds remaining returnable units'),
    );
    store.currentUserRole = 'WORKER';
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: 'Wireless Barcode Scanner',
        quantityReturned: 1,
        refundAmountUGX: 200.0,
        isRestockable: true,
        supervisorPin: '0000',
      ),
      contains('PIN approval is required'),
    );
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: 'Wireless Barcode Scanner',
        quantityReturned: 1,
        refundAmountUGX: 200.0,
        isRestockable: true,
        supervisorPin: '8492',
        reason: 'Customer exchange',
      ),
      isNull,
    );
    expect(store.itemsForBranch(branchA).first.stockQty, 6);
    expect(
      store.processReceiptReturn(
        receiptId: receipt.id,
        itemName: 'Wireless Barcode Scanner',
        quantityReturned: 1,
        refundAmountUGX: 250.0,
        isRestockable: true,
        supervisorPin: '8492',
      ),
      contains('exceeds remaining refundable balance'),
    );
    var logs = await AuditLogService.recentLogs(businessId: biz.id);
    for (
      var i = 0;
      i < 20 &&
          !(logs.any((l) => l.action == 'STOCK_TRANSFER_COMPLETED') &&
              logs.any((l) => l.action == 'POS_RECEIPT_REFUNDED'));
      i++
    ) {
      await Future.delayed(const Duration(milliseconds: 100));
      logs = await AuditLogService.recentLogs(businessId: biz.id);
    }
    expect(logs.any((l) => l.action == 'STOCK_TRANSFER_COMPLETED'), isTrue);
    expect(logs.any((l) => l.action == 'POS_RECEIPT_REFUNDED'), isTrue);
  });
}
