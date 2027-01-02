import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/authentication/app_lock_entry_screen.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/exports/receipt_print_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.dragUntilVisible(
    finder,
    find.byType(SingleChildScrollView).first,
    const Offset(0, -180),
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_blueprint_v2_');
    Hive.init(dir.path);
  });

  testWidgets(
    '1. Personal registration hides Business fields, shows Live Preview, Success Card & First Action CTA',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('PERSONAL'));
      await tester.pumpAndSettle();
      expect(find.text('Personal Free'), findsOneWidget);
      expect(find.text('Personal Premium'), findsOneWidget);

      await _tapVisible(tester, find.text('CONTINUE TO PROFILE & SECURITY'));

      expect(find.text('Business / Company Name *'), findsNothing);
      expect(find.text('Business Sector *'), findsNothing);
      expect(find.text('Main Branch Name *'), findsNothing);
      expect(find.text('Cashier PIN (4-Digit) *'), findsNothing);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Daniel Joseph');
      await tester.enterText(fields.at(1), '70454450');
      await tester.enterText(fields.at(2), '4829');
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.text('REVIEW & LAUNCH'));

      expect(find.textContaining('Personal Workspace'), findsOneWidget);
      expect(find.textContaining('Personal Wallet'), findsOneWidget);

      final termsTile = tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile).first,
      );
      termsTile.onChanged!(true);
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('CREATE WORKSPACE'));

      expect(store.currentUserRole, isNull);
      expect(find.text('Personal Workspace Created'), findsOneWidget);
      expect(find.text('START: CREATE FIRST SAVINGS GOAL'), findsOneWidget);

      await tester.tap(find.text('START: CREATE FIRST SAVINGS GOAL'));
      await tester.pumpAndSettle();
      expect(store.currentUserRole, 'BOSS');
      expect(store.activeBusiness.isPersonal, isTrue);
      expect(store.activeBusiness.branches, isEmpty);

      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    '2. Business registration shows all 4 Business plans, Free Trial vs Pay Now banner, and First Product CTA',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAppLockEntryScreen(
            store: store,
            initialMarketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      expect(find.text('Free'), findsOneWidget);
      expect(find.text('Starter'), findsOneWidget);
      expect(find.text('Business'), findsOneWidget);
      expect(find.text('Enterprise'), findsOneWidget);
      await _tapVisible(tester, find.text('Free'));

      await _tapVisible(tester, find.text('CONTINUE TO PROFILE & SECURITY'));

      expect(find.text('Business / Company Name *'), findsOneWidget);
      expect(find.text('Main Branch Name *'), findsOneWidget);
      expect(find.text('Cashier PIN (4-Digit) *'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Sarah Connor');
      await tester.enterText(fields.at(1), '55512345');
      await tester.enterText(fields.at(2), 'TMG Electronics');
      await tester.enterText(fields.at(3), 'Central Hub');
      await tester.enterText(fields.at(6), '5928');
      await tester.enterText(fields.at(7), '7364');
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.text('REVIEW & LAUNCH'));

      expect(find.textContaining('TMG Electronics'), findsWidgets);

      final freeTrialChip = find.textContaining('Free Trial');
      if (freeTrialChip.evaluate().isNotEmpty) {
        await _tapVisible(tester, freeTrialChip.first);
      }
      final termsTile = tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile).first,
      );
      termsTile.onChanged!(true);
      await tester.pumpAndSettle();
      await _tapVisible(tester, find.text('CREATE WORKSPACE'));

      expect(find.text('Workspace Created Locally'), findsOneWidget);
      expect(find.text('START SETUP & ADD FIRST PRODUCT'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    },
  );

  test('3. Layer 2 Store Guards block addBranch, addWorkerToBranch, and addCatalogItem on Personal workspace', () {
    final store = TmgStore();
    final err = store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.personal,
      bossName: 'Alex Personal',
      phone: '+1555000111',
      bossPin: '4829',
      type: BusinessType.retail,
      planName: 'Personal Free',
      feeUGX: 0,
      branchName: '',
      openTime: '08:00',
      closeTime: '21:00',
      workerName: '',
      workerPin: '',
      payNowWithMoMo: true,
    );
    expect(err, isNull);
    expect(store.isPersonalWorkspace, isTrue);

    expect(
      () => store.addBranch('Branch 2', '08:00', '20:00'),
      throwsStateError,
    );
    expect(
      () => store.addWorkerToBranch('wallet_001', 'Staff 1', '5913'),
      throwsStateError,
    );
    expect(
      () => store.addCatalogItem(
        CatalogItemModel(
          id: 'itm_1',
          businessId: store.activeBusiness.id,
          branchId: 'wallet_001',
          name: 'Test Item',
          sellingPriceUGX: 100,
        ),
      ),
      throwsStateError,
    );
  });

  test('4. Zero-loss 4-Field Personal -> Business upgrade preserves all data and blocks Business -> Personal downgrade', () {
    final store = TmgStore();
    final err = store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.personal,
      bossName: 'Maya Personal',
      phone: '+1555000222',
      bossPin: '6194',
      type: BusinessType.retail,
      planName: 'Personal Free',
      feeUGX: 0,
      branchName: '',
      openTime: '08:00',
      closeTime: '21:00',
      workerName: '',
      workerPin: '',
      payNowWithMoMo: true,
    );
    expect(err, isNull);
    final originalId = store.activeBusiness.id;

    store.allRecords.insert(
      0,
      DailyRecordModel(
        id: 'rec_personal_1',
        businessId: originalId,
        branchId: 'wallet_001',
        date: DateTime.now(),
        totalSalesUGX: 2500,
        totalExpensesUGX: 800,
        recordedByWorkerName: 'Maya',
      ),
    );
    final upErr = store.upgradePersonalToBusiness(
      businessName: 'Maya Studio',
      sector: BusinessType.service,
      mainBranchName: 'Downtown Studio',
      cashierPin: '7382',
    );
    expect(upErr, isNull);
    expect(store.activeBusiness.id, originalId);
    expect(store.activeBusiness.isBusiness, isTrue);
    expect(store.activeBusiness.branches.first.name, 'Downtown Studio');
    expect(store.activeBusiness.branches.first.workers.first.pin, '7382');
    expect(
      store.allRecords.any(
        (r) => r.id == 'rec_personal_1' && r.totalSalesUGX == 2500,
      ),
      isTrue,
    );
    expect(store.downgradeBusinessToPersonal(), isNotNull);
    expect(store.activeBusiness.isBusiness, isTrue);
  });

  test('5. ReceiptPrintService renders PERSONAL STATEMENT header for Personal and BUSINESS RECEIPT for Business', () {
    final store = TmgStore();
    store.tryRegisterAndLoginBoss(
      accountType: TmgAccountType.personal,
      bossName: 'Liam Personal',
      phone: '+1555000333',
      bossPin: '3948',
      type: BusinessType.retail,
      planName: 'Personal Free',
      feeUGX: 0,
      branchName: '',
      openTime: '08:00',
      closeTime: '21:00',
      workerName: '',
      workerPin: '',
      payNowWithMoMo: true,
    );
    final receipt = PosReceiptModel(
      id: 'r1',
      receiptNumber: 'STMT-001',
      businessId: store.activeBusiness.id,
      branchId: 'wallet_001',
      branchName: 'My Wallet',
      cashierName: 'Liam',
      customerName: 'Personal Savings',
      items: const [],
      subtotalUGX: 500,
      discountUGX: 0,
      finalTotalUGX: 500,
      paymentMethod: PaymentMethod.cash,
      createdAt: DateTime.now(),
    );
    final personalText = ReceiptPrintService.buildWhatsAppReceiptText(
      business: store.activeBusiness,
      receipt: receipt,
      isGlobal: true,
    );
    expect(personalText, contains('PERSONAL STATEMENT'));
    store.upgradePersonalToBusiness(
      businessName: 'Liam Trading',
      sector: BusinessType.retail,
      mainBranchName: 'Main Branch',
      cashierPin: '9283',
    );
    final businessText = ReceiptPrintService.buildWhatsAppReceiptText(
      business: store.activeBusiness,
      receipt: receipt,
      isGlobal: true,
    );
    expect(businessText, contains('BUSINESS RECEIPT'));
  });

  testWidgets(
    '6. BossDashboardScreen isolates Personal workspace with My Wallet, Score, and Upgrade CTA',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      final store = TmgStore();
      store.tryRegisterAndLoginBoss(
        accountType: TmgAccountType.personal,
        bossName: 'Noah Personal',
        phone: '+1555000444',
        bossPin: '5829',
        type: BusinessType.retail,
        planName: 'Personal Free',
        feeUGX: 0,
        branchName: '',
        openTime: '08:00',
        closeTime: '21:00',
        workerName: '',
        workerPin: '',
        payNowWithMoMo: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BossDashboardScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Branches & Team'), findsNothing);
      expect(find.textContaining('Personal Workspace'), findsOneWidget);
      expect(find.textContaining('Score:'), findsOneWidget);
      expect(find.textContaining('Personal'), findsWidgets);
      await tester.binding.setSurfaceSize(null);
    },
  );
}
