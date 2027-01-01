import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/features/inventory/catalog_inventory_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_sprint1_rbac_');
    Hive.init(dir.path);
  });
  testWidgets(
    'AC-001, AC-002, AC-003 & EC-006: Strict Role Separation (Owner vs Supervisor vs Worker) & Branch Isolation',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final w0 = biz.branches.first.workers.first;
      biz.branches.first.workers[0] = WorkerModel(
        id: w0.id,
        name: w0.name,
        branchId: w0.branchId,
        pin: '4829',
        role: w0.role,
      );
      biz.branches.first.workers.add(
        WorkerModel(
          id: 'sup_1',
          name: 'Grace Supervisor',
          branchId: 'br_demo_1',
          pin: '9514',
          role: 'SUPERVISOR',
        ),
      );
      final workerOk = store.loginAsWorker(
        businessId: biz.id,
        branchId: 'br_demo_1',
        pin: '4829',
      );
      expect(workerOk, isTrue);
      expect(store.currentUserRole, 'WORKER');
      expect(store.canViewWholesaleCosts, isFalse);
      expect(store.canCreateProducts, isFalse);
      expect(store.canAccessRoute('/inventory'), isFalse);
      final workerItems = store.catalogItems;
      expect(workerItems.any((i) => i.branchId == 'br_demo_2'), isFalse);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CatalogInventoryScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('ACCESS DENIED \u2014 INVENTORY RESTRICTED'),
        findsOneWidget,
      );
      final supOk = store.loginAsWorker(
        businessId: biz.id,
        branchId: 'br_demo_1',
        pin: '9514',
      );
      expect(supOk, isTrue);
      expect(store.currentUserRole, 'SUPERVISOR');
      expect(store.canViewWholesaleCosts, isFalse);
      expect(store.canCreateProducts, isFalse);
      expect(store.canManageStock, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CatalogInventoryScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('+ Add'), findsNothing);
      expect(find.textContaining('Cost:'), findsNothing);
      expect(find.textContaining('Margin:'), findsNothing);
      final bossOk = store.loginAsBoss(phoneOrName: biz.phone, pin: '0000');
      expect(bossOk, isTrue);
      expect(store.canViewWholesaleCosts, isTrue);
      expect(store.canCreateProducts, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CatalogInventoryScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('+ Add'), findsOneWidget);
      expect(find.textContaining('Cost:'), findsWidgets);
    },
  );
}
