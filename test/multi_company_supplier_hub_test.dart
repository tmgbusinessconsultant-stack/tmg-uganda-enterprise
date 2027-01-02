import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_multi_sup_');
    Hive.init(dir.path);
  });

  test('Multi-Company Supplier Hub: One distributor serves 2 Bosses with strict isolation from unrelated suppliers', () {
    final store = TmgStore();
    store.currentUserRole = 'BOSS'; // auth setup: BOSS can switch businesses (canSwitchBusiness gate)
    final bizA = store.activeBusiness;

    // Create Company B owned by a second Boss
    final bizB = BusinessModel(
      id: 'biz_client_b',
      bossName: 'Al-Noor Hardware Doha',
      phone: '+97455112233',
      bossPin: '4321',
      businessType: bizA.businessType,
      planName: 'Enterprise',
      monthlyFeeUGX: 0,
      amountPaidUGX: 0,
      currencyCode: 'QAR',
      dialCode: '+974',
      branches: [
        BranchModel(
          id: 'br_b1',
          name: 'Salwa Road Branch',
          openTime: '08:00',
          closeTime: '22:00',
          workers: [],
        ),
      ],
    );
    store.businesses.add(bizB);

    // Boss A adds distributor +97470454451
    store.switchActiveBusiness(bizA.id);
    store.addSupplier(
      name: 'Gulf Pipe Supply',
      phone: '+97470454451',
      initialPin: '739164',
    );
    final supLinkA = store.suppliers.last;
    store.createSupplierOrder(
      supplierId: supLinkA.id,
      branchId: bizA.branches.first.id,
      items: const [OrderItem(name: 'Brass Valve', qty: 5, expectedPrice: 20)],
    );

    // Boss B adds the same distributor +97470454451 + an unrelated supplier
    store.switchActiveBusiness(bizB.id);
    store.addSupplier(
      name: 'Gulf Pipe Supply',
      phone: '+97470454451',
      initialPin: '739164',
    );
    final supLinkB = store.suppliers.last;
    store.addSupplier(
      name: 'Other Unrelated Vendor',
      phone: '+97499998888',
      initialPin: '112233',
    );
    final unrelatedSup = store.suppliers.last;

    store.createSupplierOrder(
      supplierId: supLinkB.id,
      branchId: 'br_b1',
      items: const [
        OrderItem(name: 'PVC Pipe 2-Inch', qty: 10, expectedPrice: 30),
      ],
    );
    store.createSupplierOrder(
      supplierId: unrelatedSup.id,
      branchId: 'br_b1',
      items: const [
        OrderItem(name: 'Secret Competitor Item', qty: 1, expectedPrice: 999),
      ],
    );

    // Distributor logs in once -> sees 2 client companies & 2 orders (never the unrelated vendor's order!)
    final loginRes = store.loginAsSupplier(
      phoneOrCode: '+97470454451',
      plainPin: '739164',
    );
    expect(loginRes.success, isTrue);

    final linked = store.linkedSupplierAccountsForCurrentSupplier();
    expect(linked.length, 2);

    final allMyOrders = store.supplierOrdersForCurrentSupplier();
    expect(allMyOrders.length, 2);
    expect(allMyOrders.any((o) => o.supplierId == unrelatedSup.id), isFalse);

    // Filter strictly to Company B
    final bizBOrders = store.supplierOrdersForCurrentSupplier(
      filterBusinessId: bizB.id,
    );
    expect(bizBOrders.length, 1);
    expect(bizBOrders.first.companyId, bizB.id);
  });
}
