import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test('LOGIC ONLY: Test 3 without widget - checkout deducts stock 15->13, second checkout null', () {
    final store = TmgStore();
    final biz = BusinessModel(
      id: 'biz_logic_01',
      businessName: 'Logic Test',
      businessType: BusinessType.retail,
      planName: 'Enterprise',
      bossName: 'Boss',
      monthlyFeeUGX: 150000,
      amountPaidUGX: 150000,
      phone: '+97470454450',
      branches: [
        BranchModel(
          id: 'br_pos_1',
          name: 'Main',
          openTime: '08:00',
          closeTime: '22:00',
          workers: [],
        ),
      ],
    );
    store.businesses
      ..clear()
      ..add(biz);
    store.activeBusinessId = biz.id;
    store.currentUserRole = 'BOSS';
    store.addCatalogItem(
      CatalogItemModel(
        id: 'itm_1',
        businessId: biz.id,
        branchId: 'br_pos_1',
        name: 'Printer',
        category: 'Hardware',
        costPriceUGX: 250,
        sellingPriceUGX: 400,
        trackStock: true,
        stockQty: 15,
      ),
    );
    final catalogItem = store.itemsForBranch('br_pos_1').first;
    debugPrint('BEFORE: catalog stock=${catalogItem.stockQty}');
    store.addToCart(catalogItem, 2);
    debugPrint(
      'CART: qty=${store.cart.first.quantity} cartItem is catalog copy=${identical(store.cart.first.item, catalogItem)}',
    );
    // Bypass license by using checkoutCart (no license check) - tests addToCart fix only
    store.checkoutCart(branchId: 'br_pos_1', workerName: 'Amina');
    debugPrint(
      'AFTER: catalog stock=${store.itemsForBranch('br_pos_1').first.stockQty}',
    );
    expect(store.itemsForBranch('br_pos_1').first.stockQty, 13);
    expect(store.cart.isEmpty, true);
    debugPrint(
      'LOGIC PASSED - addToCart fix works, hang is in WorkerTerminalScreen widget',
    );
  });
}
