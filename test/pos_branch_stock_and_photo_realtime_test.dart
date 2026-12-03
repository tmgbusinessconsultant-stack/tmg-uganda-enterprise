import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/firebase/firebase_sync_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  const sampleDataUri =
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

  testWidgets('Boss adds branch stock with photo -> Worker POS of that branch receives stock & photo in real time', (tester) async {
    final bossStore = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    final biz = bossStore.activeBusiness;
    if (biz.branches.length < 2) {
      biz.branches.add(
        BranchModel(
          id: 'br_2',
          name: 'Entebbe Branch',
          openTime: '08:00',
          closeTime: '21:00',
          workers: [
            WorkerModel(
              id: 'w_entebbe',
              name: 'Grace',
              branchId: 'br_2',
              pin: '4321',
            ),
          ],
        ),
      );
    }

    final err = bossStore.addCatalogItem(
      CatalogItemModel(
        id: 'item_br2_photo',
        businessId: biz.id,
        branchId: 'br_2',
        name: 'Kampala Fresh Juice 500ml',
        category: 'Beverages',
        costPriceUGX: 1500,
        sellingPriceUGX: 2500,
        stockQty: 42,
        imageUrl: sampleDataUri,
      ),
    );
    expect(err, isNull);

    final savedItem = bossStore.itemsForBranch('br_2').firstWhere((i) => i.id == 'item_br2_photo');
    expect(savedItem.stockQty, 42);
    expect(savedItem.imageUrl, sampleDataUri);

    final workerStore = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    workerStore.activeBusiness.branches
      ..clear()
      ..addAll(biz.branches);
    workerStore.currentUserRole = 'WORKER';
    workerStore.loggedInBranchId = 'br_2';
    workerStore.loggedInUserName = 'Grace';

    workerStore.applyCloudSnapshotForTest(
      CloudBusinessSnapshot(
        businessId: biz.id,
        items: [savedItem],
      ),
    );

    expect(workerStore.itemsForBranch('br_1').any((i) => i.id == 'item_br2_photo'), isFalse);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkerTerminalScreen(store: workerStore),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Kampala Fresh Juice 500ml'), findsOneWidget);
    expect(find.textContaining('(42 left)'), findsOneWidget);
    expect(find.byType(Image), findsAtLeastNWidgets(1));

    final restocked = CatalogItemModel(
      id: savedItem.id,
      businessId: savedItem.businessId,
      branchId: savedItem.branchId,
      name: savedItem.name,
      category: savedItem.category,
      costPriceUGX: savedItem.costPriceUGX,
      sellingPriceUGX: savedItem.sellingPriceUGX,
      stockQty: 60,
      imageUrl: savedItem.imageUrl,
    );
    workerStore.applyCloudSnapshotForTest(
      CloudBusinessSnapshot(
        businessId: biz.id,
        items: [restocked],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('(60 left)'), findsOneWidget);
    expect(base64Decode(sampleDataUri.split(',').last).isNotEmpty, isTrue);
  });
}
