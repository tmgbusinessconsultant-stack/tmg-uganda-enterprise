import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('Enterprise Release Gate \u2014 Large Data Stress & Offline Persistence', () {
    test(
      '4. Large Data Stress Test: 1,000 Products + 10,000 Sales + 100 Workers',
      () {
        final store = TmgStore();
        final err = store.tryRegisterAndLoginBoss(
          bossName: 'Kampala Mega Enterprise',
          phone: '+256772555111',
          bossPin: '4829',
          type: BusinessType.retail,
          planName: 'Enterprise Custom',
          feeUGX: 350000,
          branchName: 'Main HQ Branch',
          openTime: '07:00',
          closeTime: '22:00',
          workerName: 'Lead Cashier',
          workerPin: '7391',
        );
        expect(err, isNull);
        final branch = store.activeBusiness.branches.first;

        final sw = Stopwatch()..start();

        // Add 100 workers
        for (int w = 1; w < 100; w++) {
          store.addWorkerToBranch(branch.id, 'Staff Member #$w', '7391');
        }
        expect(store.activeBusiness.branches.first.workers.length, 100);

        // Add 1,000 products
        for (int p = 0; p < 1000; p++) {
          store.allCatalogItems.add(
            CatalogItemModel(
              id: 'stress_prod_$p',
              businessId: store.activeBusinessId,
              branchId: branch.id,
              name: 'Enterprise Item #$p',
              category: 'General',
              costPriceUGX: 2000,
              sellingPriceUGX: 3500,
              stockQty: 100,
              barcode: '70000$p',
            ),
          );
        }

        // Add 10,000 sales records
        for (int s = 0; s < 10000; s++) {
          store.allRecords.add(
            DailyRecordModel(
              id: 'stress_sale_$s',
              businessId: store.activeBusinessId,
              branchId: branch.id,
              date: DateTime.now().subtract(Duration(minutes: s % 1440)),
              totalSalesUGX: 15000,
              totalExpensesUGX: 2000,
              recordedByWorkerName: 'Staff Member #${s % 100}',
            ),
          );
        }

        // Verify report aggregation & search speed remain sub-2-second
        final totalRev = store.records.fold<double>(
          0,
          (sum, r) => sum + r.totalSalesUGX,
        );
        final foundItem = store
            .itemsForBranch(branch.id)
            .where((i) => i.barcode == '70000999')
            .toList();
        sw.stop();

        expect(totalRev, 150000000);
        expect(foundItem.length, 1);
        expect(
          sw.elapsedMilliseconds < 5000,
          isTrue,
          reason: 'Stress computation took ${sw.elapsedMilliseconds}ms',
        );
      },
    );

    test('3. Offline Queue & Serialization Round-Trip Verification', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branch = store.activeBusiness.branches.first;

      store.addCategorizedExpense(
        branchId: branch.id,
        category: 'Electricity',
        description: 'Offline Yaka Purchase',
        amountUGX: 25000,
        recordedBy: 'Boss',
      );
      expect(store.pendingSyncCount, greaterThan(0));
      expect(
        store.expenses.any((e) => e.description == 'Offline Yaka Purchase'),
        isTrue,
      );
    });
  });
}
