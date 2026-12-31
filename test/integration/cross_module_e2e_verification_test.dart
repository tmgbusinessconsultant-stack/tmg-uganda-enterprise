import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/capabilities/capability_registry_validator.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/domain/enterprise_document.dart';
import 'package:tmg_app/features/ai_center/services/document_audit_service.dart';
import 'package:tmg_app/features/ai_center/services/document_governance_service.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/supplier_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';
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

Future<void> _issueValidEnterpriseLicense(String tenantId) async {
  final now = DateTime.now().toUtc();
  final unsigned = SignedWorkspaceLicense(
    licenseId: 'lic_e2e_$tenantId',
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
  );
}

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_e2e_integration_');
    Hive.init(dir.path);
  });

  setUp(() {
    ProcurementEngine.clearForTest();
    TmgWorkspaceAuthorizationService.resetStateForTesting();
  });

  tearDown(() {
    TmgWorkspaceAuthorizationService.resetStateForTesting();
  });

  TmgStore createEnterpriseStore({
    required String businessId,
    BusinessType sector = BusinessType.retail,
    String currency = 'QAR',
    String role = 'BOSS',
    String actorName = 'Director Amina',
  }) {
    final store = TmgStore();
    final biz = BusinessModel(
      id: businessId,
      businessName: 'Al-Wakra International Enterprise',
      bossName: 'Director Amina',
      phone: '+97444112233',
      businessType: sector,
      planName: 'Enterprise',
      monthlyFeeUGX: 0,
      amountPaidUGX: 0,
      branches: [
        BranchModel(
          id: 'MAIN',
          name: 'Main Branch',
          openTime: '08:00',
          closeTime: '22:00',
          workers: const [],
        ),
      ],
      currencyCode: currency,
      isDemo: false,
      lifecycleState: WorkspaceLifecycleState.active,
    );
    store.businesses
      ..clear()
      ..add(biz);
    store.activeBusinessId = businessId;
    store.currentUserRole = role;
    store.loggedInUserName = actorName;
    return store;
  }

  group('Audit 04 Section 8: Cross-Module End-to-End Business Process Verification', () {
    test('Flow 1: POS Checkout -> Receipt -> Stock Deduction -> Financial Record & Idempotency', () async {
      const bizId = 'biz_e2e_pos_qar';
      final store = createEnterpriseStore(
        businessId: bizId,
        sector: BusinessType.retail,
        currency: 'QAR',
        role: 'WORKER',
        actorName: 'Cashier Tariq',
      );

      final item = CatalogItemModel(
        id: 'cat_e2e_1',
        businessId: bizId,
        branchId: 'MAIN',
        name: 'Arabica Coffee Beans 1kg',
        category: 'Beverages',
        costPriceUGX: 40,
        sellingPriceUGX: 65,
        stockQty: 20,
        reorderLevel: 5,
        trackStock: true,
      );
      store.addCatalogItem(item);

      // Unlicensed production workspace must fail closed on POS mutations
      store.addToCart(item, 3);
      final blockedReceipt = store.checkoutCartWithReceipt(
        branchId: 'MAIN',
        workerName: 'Cashier Tariq',
      );
      expect(blockedReceipt, isNull);
      expect(store.allCatalogItems.first.stockQty, 20);

      // Issue signed enterprise license and complete POS checkout
      await _issueValidEnterpriseLicense(bizId);

      final initialDailySales = store.records.fold<double>(
        0,
        (sum, r) => sum + r.totalSalesUGX,
      );

      final receipt = store.checkoutCartWithReceipt(
        branchId: 'MAIN',
        workerName: 'Cashier Tariq',
        customerName: 'Noor Cafe',
        idempotencyKey: 'idem_pos_e2e_001',
      );

      expect(receipt, isNotNull);
      expect(receipt!.subtotal, 195);
      expect(store.allCatalogItems.first.stockQty, 17);

      final updatedDailySales = store.records.fold<double>(
        0,
        (sum, r) => sum + r.totalSalesUGX,
      );
      expect(updatedDailySales - initialDailySales, 195);

      // Idempotent retry must not double-deduct stock or create duplicate sales
      final duplicateReceipt = store.checkoutCartWithReceipt(
        branchId: 'MAIN',
        workerName: 'Cashier Tariq',
        customerName: 'Noor Cafe',
        idempotencyKey: 'idem_pos_e2e_001',
      );
      expect(duplicateReceipt?.id, receipt.id);
      expect(store.allCatalogItems.first.stockQty, 17);
    });

    test('Flow 2: Purchase Request -> Executive Approval -> PO -> Delivery -> Stock Update & Settlement', () async {
      const bizId = 'biz_e2e_proc_aed';
      final store = createEnterpriseStore(
        businessId: bizId,
        sector: BusinessType.hardware,
        currency: 'AED',
        role: 'WORKER',
        actorName: 'Storekeeper Omar',
      );

      store.allSuppliers.add(
        SupplierModel(
          id: 'sup_gulf_01',
          businessId: bizId,
          name: 'Emirates Industrial Supply',
          phone: '+97143001122',
          category: 'Hardware',
        ),
      );

      final existingItem = CatalogItemModel(
        id: 'cat_cement_01',
        businessId: bizId,
        branchId: 'MAIN',
        name: 'Portland Cement 50kg',
        category: 'Building Materials',
        costPriceUGX: 25,
        sellingPriceUGX: 32,
        stockQty: 10,
        reorderLevel: 5,
        trackStock: true,
      );
      store.addCatalogItem(existingItem);

      final req = ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: 'MAIN',
        supplierId: 'sup_gulf_01',
        items: [
          const OrderItem(
            name: 'Portland Cement 50kg',
            qty: 40,
            expectedPrice: 25,
          ),
        ],
        approvalThreshold: 500,
      );
      expect(req.stage, ProcurementStage.pendingApproval);
      expect(req.currencyCode, 'AED');

      final workerApproveErr = ProcurementEngine.approveRequisition(
        store: store,
        requisitionId: req.id,
      );
      expect(workerApproveErr, isNotNull);

      store.currentUserRole = 'BOSS';
      store.loggedInUserName = 'Director Amina';
      expect(
        ProcurementEngine.approveRequisition(
          store: store,
          requisitionId: req.id,
        ),
        isNull,
      );
      expect(req.stage, ProcurementStage.approved);

      final po = ProcurementEngine.issuePurchaseOrder(
        store: store,
        requisitionId: req.id,
      );
      expect(po, isNotNull);
      expect(req.stage, ProcurementStage.poIssued);

      final recvErr = ProcurementEngine.receiveDeliveryAndRestock(
        store: store,
        requisitionId: req.id,
        supplierInvoiceRef: 'INV-DXB-9001',
      );
      expect(recvErr, isNull);
      expect(req.stage, ProcurementStage.delivered);
      expect(store.allCatalogItems.first.stockQty, 50);

      final auditEntries = await AuditLogService.all(businessId: bizId);
      expect(
        auditEntries.any((e) => e.action == 'PROCUREMENT_DELIVERY_RECEIVED'),
        isTrue,
      );
      expect(
        await AuditLogService.verifyChainIntegrity(businessId: bizId),
        isTrue,
      );

      final settleErr = ProcurementEngine.settleSupplierInvoice(
        store: store,
        requisitionId: req.id,
        paymentAmount: 1000,
      );
      expect(settleErr, isNull);
      expect(req.stage, ProcurementStage.invoicedAndPaid);
    });

    test('Flow 3: Document Creation -> Review -> Executive Approval -> E-Signature -> Revision Reset & Audit', () async {
      const bizId = 'biz_e2e_docs';
      final boss = TmgUserContext.verified(
        userId: 'usr_boss_e2e',
        userName: 'Director Amina',
        roleCode: 'BOSS',
        businessId: bizId,
      );

      final doc = await EnterpriseDocumentCenterService.createFromTemplate(
        user: boss,
        template: EnterpriseDocumentCenterService.complianceTemplates.first,
      );
      expect(doc.documentStatus, DocumentWorkflowStatus.inReview);

      final approveErr = await EnterpriseDocumentCenterService.approveAndSign(
        user: boss,
        documentId: doc.id,
        signatureNote: 'Board Ratified SOP',
      );
      expect(approveErr, isNull);
      expect(doc.documentStatus, DocumentWorkflowStatus.approved);

      final gov = DocumentGovernanceService.instance.recordFor(doc.id);
      expect(gov.signatureStatus, 'signed');
      expect(gov.signatures.single.signatureHash, isNotEmpty);

      final revised = await EnterpriseDocumentCenterService.commitRevision(
        user: boss,
        documentId: doc.id,
        updatedPlainText: 'Updated SOP v1.1 clauses',
        changeSummary: 'Annual compliance update',
      );
      expect(revised?.version, 'v1.1');
      expect(revised?.documentStatus, DocumentWorkflowStatus.inReview);

      final auditActions = DocumentAuditService.instance.allEvents
          .where((l) => l.businessId == bizId && l.documentId == doc.id)
          .map((l) => l.action)
          .toList();
      expect(
        auditActions,
        containsAll([
          'CreatedFromTemplate',
          'Approved',
          'Signed',
          'VersionCommitted',
        ]),
      );
    });

    test(
      'Flow 4: Sector Tenant Isolation & Multi-Currency Round-Trip (Pharmacy)',
      () {
        final storeA = createEnterpriseStore(
          businessId: 'biz_doha_rx',
          sector: BusinessType.pharmacy,
          currency: 'QAR',
        );
        final storeB = createEnterpriseStore(
          businessId: 'biz_muscat_rx',
          sector: BusinessType.pharmacy,
          currency: 'OMR',
        );

        storeA.allPrescriptions.add(
          PharmacyPrescriptionModel(
            id: 'rx_doha_1',
            businessId: storeA.activeBusinessId,
            patientName: 'Fatima Al-Thani',
            medicinesSummary: 'Amoxicillin 500mg',
            totalFeeUGX: 85,
            currencyCode: storeA.activeBusiness.currencyCode,
          ),
        );

        expect(storeA.prescriptions.length, 1);
        expect(storeA.prescriptions.single.currencyCode, 'QAR');
        expect(storeB.prescriptions, isEmpty);
      },
    );

    test('Flow 5: Global Capability Registry Verification Records pass production gate checks', () {
      final validation = CapabilityRegistryValidator.validate(
        verificationRecords: TmgCapabilityRegistry.verificationRecords,
      );
      expect(validation.isValid, isTrue);
      expect(
        TmgCapabilityRegistry
            .verificationRecords['documents.vault.governance']!
            .meetsProductionGate,
        isTrue,
      );
    });
  });
}
