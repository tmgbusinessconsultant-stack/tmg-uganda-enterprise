import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test('sale returns survive restart (Hive roundtrip)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync('tmg_refund_persist_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await Hive.close();
    Hive.init(dir.path);
    final s1 = TmgStore();
    await s1.initOfflineStorage();
    s1.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.uganda);
    final branch = s1.activeBusiness.branches.first;
    final item = s1.itemsForBranch(branch.id).first;
    s1.addToCart(item, 1);
    final receipt = s1.checkoutCartWithReceipt(
      branchId: branch.id,
      workerName: 'Sarah',
      paymentMethod: PaymentMethod.cash,
    )!;
    expect(
      s1.processReceiptReturn(
        receiptId: receipt.id,
        itemName: item.name,
        quantityReturned: 1,
        refundAmountUGX: item.sellingPriceUGX,
        isRestockable: true,
        operationId: 'persist-1',
      ),
      isNull,
    );
    await Future<void>.delayed(const Duration(milliseconds: 800));
    final s2 = TmgStore();
    await s2.initOfflineStorage();
    expect(s2.allReceipts.any((r) => r.id == receipt.id), isTrue);
    expect(
      s2.allSaleReturns.where((r) => r.operationId == 'persist-1').length,
      1,
    );
    s1.dispose();
    s2.dispose();
  });
}
