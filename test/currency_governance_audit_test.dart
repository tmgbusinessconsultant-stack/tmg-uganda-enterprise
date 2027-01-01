import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/business_audit_log.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_currency_policy_');
    Hive.init(dir.path);
  });

  group('Enterprise Currency Policy, BusinessAuditLog, Migration & Mixed-Currency Reporting', () {
    test('1. Pre-sale currency change vs post-sale historical immutability & mixed-currency totals', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.enterDemoWorkspace(role: 'BOSS');
      store.allReceipts.clear();
      store.allRecords.clear();

      expect(store.hasCompletedSales, isFalse);
      await store.updateBusinessCurrency('QAR');
      expect(store.activeBusiness.currencyCode, 'QAR');

      store.allReceipts.add(
        PosReceiptModel(
          id: 'rec_qar_1',
          receiptNumber: 'RCP-001',
          businessId: store.activeBusinessId,
          branchId: store.activeBusiness.branches.first.id,
          branchName: 'Main Branch',
          cashierName: 'Amina',
          items: const [],
          subtotalUGX: 1000,
          finalTotalUGX: 1000,
          currencyCode: 'QAR',
          createdAt: DateTime(2026, 11, 23),
        ),
      );
      expect(store.hasCompletedSales, isTrue);

      await store.updateBusinessCurrency('USD');
      expect(store.activeBusiness.currencyCode, 'USD');
      expect(store.receipts.first.currencyCode, 'QAR');

      store.allReceipts.add(
        PosReceiptModel(
          id: 'rec_usd_1',
          receiptNumber: 'RCP-002',
          businessId: store.activeBusinessId,
          branchId: store.activeBusiness.branches.first.id,
          branchName: 'Main Branch',
          cashierName: 'Amina',
          items: const [],
          subtotalUGX: 500,
          finalTotalUGX: 500,
          currencyCode: 'USD',
          createdAt: DateTime(2026, 11, 23),
        ),
      );

      final grouped = store.revenueByCurrency();
      expect(grouped['QAR'], 1000.0);
      expect(grouped['USD'], 500.0);

      final logs = store.businessAuditLogsForActiveCompany();
      expect(
        logs.any(
          (l) =>
              l.fieldName == 'currencyCode' &&
              l.oldValue == 'QAR' &&
              l.newValue == 'USD',
        ),
        isTrue,
      );
    });

    test('2. Migration resolveCurrency & central updateBusinessProfile audit logging', () async {
      final legacyReceiptJson = {
        'id': 'rcp_legacy_1',
        'receiptNumber': 'RCP-OLD-1',
        'businessId': 'biz_001',
        'branchId': 'br_001',
        'branchName': 'Main Branch',
        'cashierName': 'Kato',
        'items': const [],
        'subtotalUGX': 25000,
        'finalTotalUGX': 25000,
        'createdAt': DateTime(2026, 10, 1).toIso8601String(),
      };
      final migrated = PosReceiptModel.fromMap(
        legacyReceiptJson,
        fallbackCurrency: 'QAR',
      );
      expect(migrated.currencyCode, 'QAR');
      expect(migrated.toMap()['currencyCode'], 'QAR');
      expect(resolveCurrency(legacyReceiptJson, 'UGX'), 'UGX');

      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.enterDemoWorkspace(role: 'BOSS');
      final countBefore = store.businessAuditLogsForActiveCompany().length;
      await store.updateBusinessProfile(store.activeBusiness);
      expect(store.businessAuditLogsForActiveCompany().length, countBefore);

      await store.updateBusinessProfile(
        store.activeBusiness.copyWith(
          bossName: 'TMG Cafe and Restaurant',
          phone: '+97471111111',
          email: 'ops@tmgcafe.qa',
          address: 'West Bay, Doha',
          taxNumber: 'TAX-998877',
        ),
      );
      final updatedLogs = store.businessAuditLogsForActiveCompany();
      expect(
        updatedLogs.any(
          (l) =>
              l.fieldName == 'businessName' &&
              l.newValue == 'TMG Cafe and Restaurant',
        ),
        isTrue,
      );
      expect(
        updatedLogs.any(
          (l) => l.fieldName == 'phone' && l.newValue == '+97471111111',
        ),
        isTrue,
      );
      expect(
        updatedLogs.any(
          (l) => l.fieldName == 'email' && l.newValue == 'ops@tmgcafe.qa',
        ),
        isTrue,
      );
      expect(
        updatedLogs.any(
          (l) => l.fieldName == 'address' && l.newValue == 'West Bay, Doha',
        ),
        isTrue,
      );
      expect(
        updatedLogs.any(
          (l) => l.fieldName == 'taxNumber' && l.newValue == 'TAX-998877',
        ),
        isTrue,
      );
    });
  });
}
