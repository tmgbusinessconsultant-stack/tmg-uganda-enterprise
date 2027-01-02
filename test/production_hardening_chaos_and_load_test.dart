import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/models/supplier_model.dart';
import 'package:tmg_app/services/backup/backup_service.dart';
import 'package:tmg_app/services/backup/restore_validation_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/integrity_validator.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_prod_harden_');
    Hive.init(dir.path);
  });

  test(
    'Disaster Recovery: Encrypted Backup Round-Trip & Tamper Detection',
    () async {
      final store = TmgStore();
      final sealed = await BackupService.createEncryptedBackupFileContent(
        store,
      );
      final validErr = RestoreValidationService.validateRawBackup(sealed);
      expect(validErr, isNull);

      // Tamper with encrypted payload -> SHA-256 / AES verification must reject it
      final tampered = '${sealed.substring(0, sealed.length - 6)}XXXXXX';
      final tamperedErr = RestoreValidationService.validateRawBackup(tampered);
      expect(tamperedErr, isNotNull);
    },
  );

  test('Enterprise Load Benchmark: 10,000 Customers, 50,000 Receipts, 5,000 Items & 1,000 Suppliers', () {
    final sw = Stopwatch()..start();
    final store = TmgStore();
    final bizId = store.activeBusiness.id;
    final now = DateTime.now();

    final customers = List<CustomerModel>.generate(
      10000,
      (i) => CustomerModel(
        id: 'load_c_$i',
        businessId: bizId,
        name: 'Customer $i',
        phone: '+256700${i.toString().padLeft(6, '0')}',
        visitCount: (i % 12) + 1,
        totalSpentUGX: (i + 1) * 15000.0,
        creditBalanceUGX: i % 10 == 0 ? 50000.0 : 0.0,
        lastVisitAt: now.subtract(Duration(days: i % 120)),
      ),
    );
    store.allCustomers.addAll(customers);

    final items = List<CatalogItemModel>.generate(
      5000,
      (i) => CatalogItemModel(
        id: 'load_itm_$i',
        businessId: bizId,
        branchId: 'br_1',
        name: 'Enterprise SKU $i',
        sellingPriceUGX: 12000.0,
        stockQty: i % 50,
      ),
    );
    store.allCatalogItems.addAll(items);

    final suppliers = List<SupplierModel>.generate(
      1000,
      (i) => SupplierModel(
        id: 'load_sup_$i',
        businessId: bizId,
        supplierCode: 'SUP-${1000 + i}',
        name: 'Supplier $i',
        phone: '+256772${i.toString().padLeft(6, '0')}',
        pinHash: 'hash_$i',
      ),
    );
    store.allSuppliers.addAll(suppliers);

    final receipts = List<PosReceiptModel>.generate(
      50000,
      (i) => PosReceiptModel(
        id: 'load_r_$i',
        receiptNumber: 'TMG-LOAD-$i',
        businessId: bizId,
        branchId: 'br_1',
        branchName: 'Main Branch',
        cashierName: 'Cashier 1',
        customerId: 'load_c_${i % 10000}',
        customerName: 'Customer ${i % 10000}',
        items: const [],
        subtotalUGX: 25000.0,
        finalTotalUGX: 25000.0,
        paymentMethod: PaymentMethod.cash,
        createdAt: now,
      ),
    );
    store.allReceipts.addAll(receipts);

    final creditDue = store.totalCreditOutstandingForBranch('ALL');
    final report = IntegrityValidator.validate(
      businesses: store.businesses,
      suppliers: store.suppliers,
      orders: store.allSupplierOrders,
      waterCustomers: store.allWaterCustomers,
    );
    sw.stop();

    expect(creditDue, greaterThan(0));
    expect(report.isClean, isTrue);
    expect(sw.elapsedMilliseconds, lessThan(5000));
  });
}
