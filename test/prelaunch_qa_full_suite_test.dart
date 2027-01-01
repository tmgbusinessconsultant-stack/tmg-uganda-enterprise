import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/utils/country_dial_service.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_qa_rc_');
    Hive.init(dir.path);
  });

  group('TMG Enterprise RC \u2014 Pre-Launch QA Checklist Verification (Sections 2-20)', () {
    test(
      'QA Section 3: All 9 Target Countries, Currencies & Dial Codes Auto-Sync',
      () {
        final expected = <String, List<String>>{
          'UG': ['UGX', '+256'],
          'KE': ['KES', '+254'],
          'TZ': ['TZS', '+255'],
          'RW': ['RWF', '+250'],
          'SS': ['SSP', '+211'],
          'AE': ['AED', '+971'],
          'QA': ['QAR', '+974'],
          'GB': ['GBP', '+44'],
          'US': ['USD', '+1'],
        };

        for (final entry in expected.entries) {
          final info = CountryDialService.byIso(entry.key);
          expect(info.currencyCode, entry.value[0]);
          expect(info.dialCode, entry.value[1]);
          expect(
            CountryDialService.byCurrency(entry.value[0]).dialCode,
            entry.value[1],
          );
          expect(
            CurrencyService.format(
              100,
              entry.value[0],
            ).contains(entry.value[0]),
            isTrue,
          );
        }
      },
    );

    test('QA Sections 2, 4 & 5: Subscription Tiers, Registration Currency Persistence & Worker Limits', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.clearWorkspace();
      store.registerNewClient(
        bossName: 'Doha Retail Group',
        phone: '+97470454450',
        type: BusinessType.retail,
        planName: 'Free Plan',
        feeUGX: 0,
        currencyCode: 'QAR',
        countryCode: 'QA',
        dialCode: '+974',
        branchName: 'West Bay Branch',
        openTime: '08:00',
        closeTime: '22:00',
        managerName: 'Cashier 1',
        managerPin: '6193',
        bossPin: '4829',
      );

      expect(store.activeBusiness.currencyCode, 'QAR');
      expect(store.activeBusiness.dialCode, '+974');
      expect(store.activeBusiness.maxBranchesAllowed, 1);
      expect(store.activeBusiness.maxWorkersAllowed, 1);
      expect(store.formatMoney(25.5), 'QAR 25.50');
    });

    test('QA Section 20: Enterprise Load Benchmark (1,000 Products, 10,000 Receipts, 500 Customers, 100 Workers)', () {
      final sw = Stopwatch()..start();
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.clearWorkspace();

      final bizId = store.activeBusiness.id;
      final branchId = store.activeBusiness.branches.first.id;

      // 100 Workers
      final workers = List.generate(
        100,
        (i) => WorkerModel(
          id: 'w_load_$i',
          name: 'Staff Member #$i',
          branchId: branchId,
          pin: '${1000 + i}',
        ),
      );
      store.activeBusiness.branches.first.workers.addAll(workers);

      // 1,000 Products
      for (int i = 0; i < 1000; i++) {
        store.allCatalogItems.add(
          CatalogItemModel(
            id: 'load_itm_$i',
            businessId: bizId,
            branchId: branchId,
            name: 'Enterprise SKU #$i',
            category: i % 2 == 0 ? 'Groceries' : 'Electronics',
            costPriceUGX: 10.0,
            sellingPriceUGX: 15.0,
            stockQty: 50,
            reorderLevel: 5,
          ),
        );
      }

      // 500 Customers
      for (int i = 0; i < 500; i++) {
        store.allCustomers.add(
          CustomerModel(
            id: 'load_cust_$i',
            businessId: bizId,
            name: 'Client #$i',
            phone: '+9745000${i.toString().padLeft(4, '0')}',
            totalSpentUGX: 250.0,
            lastVisitAt: DateTime.now(),
          ),
        );
      }

      // 10,000 Receipts
      final now = DateTime.now();
      for (int i = 0; i < 10000; i++) {
        store.allReceipts.add(
          PosReceiptModel(
            id: 'load_rcp_$i',
            receiptNumber: 'RCPT-LOAD-$i',
            businessId: bizId,
            branchId: branchId,
            branchName: 'Main Branch',
            cashierName: 'Staff Member #1',
            items: const [],
            subtotalUGX: 45.0,
            finalTotalUGX: 45.0,
            currencyCode: 'USD',
            createdAt: now,
          ),
        );
      }

      final items = store.itemsForBranch(branchId);
      final receipts = store.receiptsForBranch(branchId);
      sw.stop();

      expect(items.length, 1000);
      expect(receipts.length, 10000);
      expect(store.customers.length, greaterThanOrEqualTo(500));
      expect(
        store.activeBusiness.branches.first.workers.length,
        greaterThanOrEqualTo(100),
      );
      expect(sw.elapsedMilliseconds, lessThan(6000));
    });
  });
}
