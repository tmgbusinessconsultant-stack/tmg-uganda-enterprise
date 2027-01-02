import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/pos/pos_receipt_security_service.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_boss_workplace_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  TmgStore createSchoolStoreWithReceipt() {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Kampala International Academy',
      bossName: 'Principal Sarah Namukasa',
      bossPin: '8492',
      phone: '+256772112233',
      type: BusinessType.school,
      planName: 'Starter',
      feeUGX: 0,
      branchName: 'Main Campus',
      openTime: '07:30',
      closeTime: '17:30',
      managerPin: '4829',
      currencyCode: 'UGX',
      countryCode: 'UG',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    final branch = biz.branches.first;
    final now = DateTime.now().toUtc();
    final sig = PosReceiptSecurityService.computeReceiptSignature(
      receiptNumber: 'TMG-202701-0101',
      businessId: biz.id,
      branchId: branch.id,
      currencyCode: 'UGX',
      subtotal: 850000.0,
      discount: 0.0,
      taxAmount: 0.0,
      finalTotal: 850000.0,
      createdAt: now,
    );
    store.allReceipts.add(
      PosReceiptModel(
        id: 'rec_school_01',
        receiptNumber: 'TMG-202701-0101',
        businessId: biz.id,
        businessName: biz.businessName,
        branchId: branch.id,
        branchName: branch.name,
        cashierName: 'Bursar Joy',
        items: const [
          ReceiptLineItem(
            itemId: 'fee_t1',
            name: 'Term 1 Tuition',
            quantity: 1,
            unitPriceUGX: 850000.0,
          ),
        ],
        subtotalUGX: 850000.0,
        finalTotalUGX: 850000.0,
        currencyCode: 'UGX',
        receiptSignature: sig,
        createdAt: now,
      ),
    );
    return store;
  }

  group(
    'Phase 2: Boss Multi-Industry Workplace & POS-to-Treasury Synchronization',
    () {
      testWidgets(
        '1. BossDashboardScreen displays School Owner Home, Fee Collection Desk telemetry & Ledger/Treasury pulse on Desktop (1280x900)',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final store = createSchoolStoreWithReceipt();

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(body: BossDashboardScreen(store: store)),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.textContaining('Kampala International Academy'),
            findsWidgets,
          );
          expect(
            find.textContaining('School & Academy Owner Home'),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              'Fee Collection Desk: 1 Official Fee Receipt(s)',
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining('Ledger & Treasury (UGX):'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        '2. BossDashboardScreen renders cleanly with zero overflow on Mobile Phone (375x812)',
        (tester) async {
          tester.view.physicalSize = const Size(375, 812);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final store = createSchoolStoreWithReceipt();

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(body: BossDashboardScreen(store: store)),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.textContaining('School & Academy Owner Home'),
            findsOneWidget,
          );
          expect(find.textContaining('Fee Collection Desk:'), findsOneWidget);
        },
      );
    },
  );
}
