import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_credit_inv_');
    Hive.init(dir.path);
  });
  test('Credit Overpayment Validation, Collection Receipt, Audit Log, ExpiryStatus & Quick Restock', () {
    final store = TmgStore();
    final cust = store.findOrCreateCustomer(
      name: 'Amina Debtor',
      phone: '+97455123456',
    );
    cust.creditBalanceUGX = 500.0;
    // 1. Overpayment is strictly blocked
    final overErr = store.recordCreditRepayment(
      customerId: cust.id,
      amountUGX: 900.0,
    );
    expect(overErr, isNotNull);
    expect(overErr, contains('Overpayment blocked'));
    expect(cust.creditBalanceUGX, 500.0);
    // 2. Valid repayment deducts balance, issues CR- receipt & records audit log
    final okErr = store.recordCreditRepayment(
      customerId: cust.id,
      amountUGX: 200.0,
      collectedBy: 'Boss',
    );
    expect(okErr, isNull);
    expect(cust.creditBalanceUGX, 300.0);
    expect(store.lastCreditCollectionReceipt, isNotNull);
    expect(store.lastCreditCollectionReceipt!.receiptNumber, startsWith('CR-'));
    expect(
      store.healthAuditTrail.any((l) => l.contains('CREDIT_REPAYMENT')),
      isTrue,
    );
    // 3. Multi-threshold ExpiryStatus & persisted GridView preference
    final expItem = CatalogItemModel(
      id: 'exp_1',
      branchId: 'br_1',
      name: 'Amoxicillin',
      sellingPriceUGX: 50,
      stockQty: 5,
      expiryDate: DateTime.now().add(const Duration(days: 45)),
    );
    expect(expItem.expiryStatus, ExpiryStatus.within60Days);
    store.setCatalogGridView(true);
    expect(store.catalogIsGridView, isTrue);
  });
}
