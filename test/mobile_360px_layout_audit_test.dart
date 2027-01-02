import 'package:tmg_app/services/analytics/ai_executive_copilot_engine.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/enterprise/ai_executive_copilot_screen.dart';
import 'package:tmg_app/features/rentals/rental_management_screen.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/features/sacco/sacco_management_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_mobile_360_');
    Hive.init(dir.path);
  });

  TmgStore createMobileStore({String currencyCode = 'USD'}) {
    final store = TmgStore();
    final biz = BusinessModel(
      id: 'biz_mob_1',
      businessName: 'TMG Mobile Flagship',
      businessType: BusinessType.retail,
      planName: 'Enterprise',
      bossName: 'Boss Sarah',
      phone: '+97470004444',
      currencyCode: currencyCode,
      monthlyFeeUGX: 150000,
      amountPaidUGX: 150000,
      branches: [
        BranchModel(
          id: 'br_mob_1',
          name: 'Main Branch',
          openTime: '08:00',
          closeTime: '20:00',
          workers: [
            WorkerModel(
              id: 'wrk_mob_1',
              name: 'Cashier Ali',
              pin: '1234',
              branchId: 'br_mob_1',
              role: 'WORKER',
            ),
          ],
        ),
      ],
    );
    store.businesses
      ..clear()
      ..add(biz);
    store.activeBusinessId = biz.id;
    store.currentUserRole = 'BOSS';
    store.loggedInUserName = 'Boss Sarah';
    store.loggedInBranchId = 'br_mob_1';
    return store;
  }

  testWidgets(
    'Small phone (360x800) renders AI Executive Co-Pilot without overflow or mid-word clipping',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = createMobileStore();
      await tester.runAsync(
        () => AiExecutiveCopilotEngine.generateBriefing(store: store),
      );
      await tester.pumpWidget(
        MaterialApp(home: AiExecutiveCopilotScreen(store: store)),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 3)),
      );
      await tester.pump();

      expect(find.text('EXECUTIVE BOARD BRIEFING'), findsOneWidget);
      expect(find.text('OPPORTUNITIES'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Small phone (360x800) renders POS Receipts & Customer Credit sheet & Worker Terminal cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = createMobileStore(currencyCode: '');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PosReceiptsAndCustomersSheet(
              store: store,
              branchId: 'br_mob_1',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Customers & Credit'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkerTerminalScreen(store: store)),
        ),
      );
      await tester.pump();
      expect(find.text('Shift Expenses ( - Optional)'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Small phone (360x800) renders Rental & SACCO SegmentedButtons without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = createMobileStore();
      await tester.pumpWidget(
        MaterialApp(home: RentalManagementScreen(store: store)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(home: SaccoManagementScreen(store: store)),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
}
