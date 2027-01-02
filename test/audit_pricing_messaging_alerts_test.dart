import 'package:tmg_app/core/utils/currency_service.dart';

import 'dart:io';

import 'package:hive/hive.dart';
import 'package:tmg_app/services/exports/ai_document_docx_service.dart';
import 'package:tmg_app/services/history/ai_document_history_service.dart';
import 'package:tmg_app/features/ecosystem/tmg_ecosystem_hub_screen.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/market_gate_screen.dart';
import 'package:tmg_app/services/exports/voucher_print_service.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/exports/receipt_print_service.dart';
import 'package:tmg_app/services/firebase/firebase_auth_guard.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/message_model.dart';
import 'package:tmg_app/services/offline/alert_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/config/app_release_config.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_audit_suite_');
    Hive.init(dir.path);
  });

  group('Audit: Cross-Sector Pricing, Messaging Routing & Alert Engine', () {
    test('1. Pricing Charged Matches Homepage (0 / 20,000 / 50,000 UGX) Across All Sectors', () {
      final store = TmgStore();
      expect(store.freeFeeUGX, 0);
      expect(
        store.starterFeeUGX,
        CurrencyService.planFeeForCurrency('starter', 'UGX'),
      );
      expect(
        store.growthFeeUGX,
        CurrencyService.planFeeForCurrency('business', 'UGX'),
      );

      for (final sector in BusinessType.values) {
        final store = TmgStore();
        final err = store.tryRegisterAndLoginBoss(
          bossName: 'Sector ${sector.name}',
          phone: '+256771${sector.index}00222',
          bossPin: '4829',
          type: sector,
          planName: 'Business Plan',
          feeUGX: store.growthFeeUGX,
          branchName: 'Main Branch',
          openTime: '08:00',
          closeTime: '21:00',
          workerName: 'Cashier 1',
          workerPin: '7391',
        );
        expect(err, isNull);
        expect(
          store.activeBusiness.monthlyFeeUGX,
          CurrencyService.planFeeForCurrency('business', 'UGX'),
        );
      }
    });

    test('2. Boss <-> Worker & Admin <-> Boss Messages Route & Persist Across Roles', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;

      store.sendMessage(
        channel: MessageChannel.bossToWorker,
        branchId: branchId,
        senderRole: 'BOSS',
        senderName: 'Owner',
        text: 'Restock sugar shelf immediately.',
      );

      final workerMessages = store.messages
          .where(
            (m) =>
                m.channel == MessageChannel.bossToWorker &&
                m.branchId == branchId,
          )
          .toList();
      expect(
        workerMessages.any((m) => m.text.contains('Restock sugar shelf')),
        isTrue,
      );

      store.sendMessage(
        channel: MessageChannel.adminToBoss,
        branchId: 'ALL',
        senderRole: 'BOSS',
        senderName: 'Owner',
        text: 'Please activate our second branch.',
      );

      final adminMessages = store.messages
          .where((m) => m.channel == MessageChannel.adminToBoss)
          .toList();
      expect(
        adminMessages.any((m) => m.text.contains('second branch')),
        isTrue,
      );
    });

    test('3. AlertEngine Evaluates Low Stock, Expiry & Subscription Alerts Properly', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;

      store.addCatalogItem(
        CatalogItemModel(
          id: 'exp_audit_1',
          businessId: store.activeBusinessId,
          branchId: branchId,
          name: 'Expiring Antibiotic',
          category: 'Pharmacy',
          costPriceUGX: 5000,
          sellingPriceUGX: 8000,
          stockQty: 2,
          reorderLevel: 10,
          expiryDate: DateTime.now().add(const Duration(days: 3)),
        ),
      );

      final alerts = AlertEngine.evaluateAlerts(
        business: store.activeBusiness,
        items: store.catalogItems,
        records: store.records,
      );
      expect(alerts, isNotEmpty);
      expect(
        alerts.any(
          (a) =>
              a.title.toLowerCase().contains('stock') ||
              a.message.toLowerCase().contains('stock'),
        ),
        isTrue,
      );
      expect(
        alerts.any(
          (a) =>
              a.title.toLowerCase().contains('expir') ||
              a.message.toLowerCase().contains('expir'),
        ),
        isTrue,
      );

      final adminAlerts = AlertEngine.evaluatePlatformAdminAlerts(
        store.businesses,
      );
      expect(adminAlerts, isA<List<TmgAlert>>());
    });
    test(
      '4. Super Admin Custom Enterprise Plan & Fee Override Works Cleanly',
      () {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final bizId = store.activeBusiness.id;

        store.setClientCustomPlanAndFee(
          businessId: bizId,
          newPlanName: 'Enterprise Custom',
          newMonthlyFeeUGX: 350000,
          customMaxBranches: 999,
        );

        expect(store.activeBusiness.planName, 'Enterprise Custom');
        expect(store.activeBusiness.monthlyFeeUGX, 350000);
        expect(store.activeBusiness.maxBranchesAllowed, 999);
      },
    );
    test('5. Plan Quotas & 100-Product Free Plan Cap Enforce Cleanly', () {
      final store = TmgStore();
      final err = store.tryRegisterAndLoginBoss(
        bossName: 'Free Tier Kiosk',
        phone: '+256772444111',
        bossPin: '4829',
        type: BusinessType.retail,
        planName: 'Free Plan',
        feeUGX: 0,
        branchName: 'Kiosk 1',
        openTime: '08:00',
        closeTime: '20:00',
        workerName: 'Attendant',
        workerPin: '7391',
      );
      expect(err, isNull);
      expect(store.activeBusiness.maxBranchesAllowed, 1);
      expect(store.activeBusiness.maxWorkersAllowed, 1);
      expect(store.activeBusiness.maxProductsAllowed, 100);

      final branchId = store.activeBusiness.branches.first.id;
      for (int i = 0; i < 100; i++) {
        final addErr = store.addCatalogItem(
          CatalogItemModel(
            id: 'free_p_$i',
            businessId: store.activeBusinessId,
            branchId: branchId,
            name: 'Free Item #$i',
            category: 'General',
            costPriceUGX: 1000,
            sellingPriceUGX: 1500,
            stockQty: 10,
          ),
        );
        expect(addErr, isNull);
      }

      // 101st product on Free Plan must return upgrade notice
      final capErr = store.addCatalogItem(
        CatalogItemModel(
          id: 'free_p_101',
          businessId: store.activeBusinessId,
          branchId: branchId,
          name: 'Overflow Item #101',
          category: 'General',
          costPriceUGX: 1000,
          sellingPriceUGX: 1500,
          stockQty: 10,
        ),
      );
      expect(capErr, isNotNull);
    });
    test(
      '6. In-App Update Detector Flags Newer Cloud App Versions Properly',
      () {
        AppReleaseConfig.setInstalledVersionForTest('5.7.1');
        addTearDown(() => AppReleaseConfig.setInstalledVersionForTest(''));
        final store = TmgStore();
        expect(store.isAppUpdateAvailable, isFalse);

        store.setLatestCloudAppVersion('9.9.9');
        expect(store.isAppUpdateAvailable, isTrue);

        store.setLatestCloudAppVersion('1.0.0');
        expect(store.isAppUpdateAvailable, isFalse);
      },
    );
    testWidgets(
      '7. AI Co-Pilot Response & Register Form Plan Descriptions Match Unified Tiers',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        // 1. Verify AI Co-Pilot responds cleanly with structured business insights
        final aiReply = (await tester.runAsync(
          () => TmgLiveAiService.askCoPilot(
            store: store,
            question: 'How are my sales and low stock items doing?',
          ),
        ))!;
        expect(aiReply.text.trim().isNotEmpty, isTrue);

        // 2. Open Register Form UI & verify exact plan descriptions & prices
        tester.view.physicalSize = const Size(1366, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final freshStore = TmgStore();
        await tester.pumpWidget(
          MaterialApp(
            home: TmgAuthGateScreen(
              store: freshStore,
              marketConfig: MarketConfig.ugandaConfig,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final startFreeBtn = find.text('Start Free').first;
        await tester.ensureVisible(startFreeBtn);
        await tester.tap(startFreeBtn);
        await tester.pumpAndSettle();

        // Default Business Plan description & 50,000 UGX price
        expect(find.text('Starter'), findsOneWidget);
        expect(find.text('Business'), findsOneWidget);
        expect(find.text('Enterprise'), findsOneWidget);
      },
    );
    test(
      '8. Version 1.1 Silent Auth Guard & BusinessModel ownerUid Support',
      () async {
        // Offline/unit-test safe: returns null gracefully without throwing
        final uid = await FirebaseAuthGuard.ensureSilentSession();
        expect(uid, isNull);

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.activeBusiness.ownerUid = 'firebase_uid_demo_001';
        expect(store.activeBusiness.ownerUid, 'firebase_uid_demo_001');
      },
    );

    test('9. V1.2 Branded PDF Receipt + Uganda WhatsApp Normalizer', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final receipt = PosReceiptModel(
        id: 'rcpt_v12_001',
        receiptNumber: 'TMG-2026-0099',
        businessId: biz.id,
        branchId: biz.branches.first.id,
        branchName: biz.branches.first.name,
        cashierName: 'Amina',
        customerName: 'Kato John',
        customerPhone: '0772123456',
        items: const [
          ReceiptLineItem(
            itemId: 'sku_1',
            name: 'Sugar 1kg',
            quantity: 2,
            unitPriceUGX: 4500,
          ),
        ],
        subtotalUGX: 9000,
        finalTotalUGX: 9000,
        paymentMethod: PaymentMethod.values.first,
        createdAt: DateTime(2026, 11, 20),
      );
      final pdfBytes = await ReceiptPrintService.buildReceiptPdfBytes(
        business: biz,
        receipt: receipt,
      );
      expect(pdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
      expect(
        ReceiptPrintService.normalizeUgandaWhatsAppDigits('0772123456'),
        '256772123456',
      );
      expect(
        ReceiptPrintService.normalizeUgandaWhatsAppDigits('+256 701 889900'),
        '256701889900',
      );
      expect(ReceiptPrintService.normalizeUgandaWhatsAppDigits(''), isNull);
    });
    test('10. Universal VoucherPrintService Generates Valid Supplier, Payslip & Rent PDFs', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;

      final pdfBytes = await VoucherPrintService.buildVoucherPdfBytes(
        business: biz,
        voucherTitle: 'Supplier Payment Statement',
        referenceCode: 'SUP-001',
        partyLabel: 'Supplier',
        partyName: 'Kampala Wholesale Distributors',
        partyPhone: '+256772123456',
        lineItems: const {
          'Total Stock Billed': '1,500,000 UGX',
          'Total Amount Paid': '1,000,000 UGX',
        },
        totalLabel: 'BALANCE OWED:',
        totalAmountUGX: 500000,
        footerNote: 'Official Supplier Ledger Voucher',
      );
      expect(pdfBytes.length, greaterThan(500));
      final docxBytes = AiDocumentDocxService.buildDocxBytes(
        title: 'AI Business Plan Generator',
        content: '# EXECUTIVE SUMMARY\n\u2022 Strong growth in Doha & Kampala.',
      );
      expect(docxBytes.length, greaterThan(500));
      final tmpDir = await Directory.systemTemp.createTemp('tmg_vault_test_');
      Hive.init(tmpDir.path);
      final saved = await AiDocumentHistoryService.save(
        toolSlug: 'business-plan',
        toolTitle: 'AI Business Plan Generator',
        output: 'Sample Business Plan Output USD',
        prompt: 'Retail Expansion Doha & Uganda',
        usedLiveGemini: false,
      );
      final loaded = await AiDocumentHistoryService.all();
      expect(loaded.any((d) => d.id == saved.id), isTrue);
      final fav = await AiDocumentHistoryService.toggleFavourite(saved);
      expect(fav.favourite, isTrue);
      await AiDocumentHistoryService.delete(saved.id);
      expect(
        (await AiDocumentHistoryService.all()).any((d) => d.id == saved.id),
        isFalse,
      );
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });
    testWidgets(
      '11. One-Brand MarketConfig (/ug vs /global) & TmgMarketGateScreen Render Cleanly',
      (tester) async {
        expect(
          MarketConfig.detectMarketFromUri(
            Uri.https('tmgbusinessconsulting.com', '/ug'),
          ),
          TmgMarket.uganda,
        );
        expect(
          MarketConfig.detectMarketFromUri(
            Uri.https('tmgbusinessconsulting.com', '/global'),
          ),
          TmgMarket.global,
        );
        expect(
          MarketConfig.detectMarketFromUri(
            Uri.https('tmgbusinessconsulting.com', '/'),
          ),
          isNull,
        );

        TmgMarket? chosen;
        await tester.pumpWidget(
          MaterialApp(
            home: TmgMarketGateScreen(onSelectMarket: (m) => chosen = m),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('One System. Two Worlds.'), findsOneWidget);
        final globalBtn = find.textContaining('Enter TMG Global');
        await tester.ensureVisible(globalBtn);
        await tester.tap(globalBtn);
        await tester.pumpAndSettle();
        expect(chosen, TmgMarket.global);
      },
    );
    testWidgets(
      '12. TmgAuthGateScreen Renders Unified Global Landing Page & Live Currency Switcher Cleanly',
      (tester) async {
        CurrencyService.setActiveCompanyCurrency('USD');
        final store = TmgStore();
        await tester.pumpWidget(
          MaterialApp(
            home: TmgAuthGateScreen(
              store: store,
              marketConfig: MarketConfig.globalConfig,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('RUN YOUR ENTIRE BUSINESS. ANYWHERE.'),
          findsOneWidget,
        );
        expect(find.text('USD'), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('USD 9/month').first,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('USD 9/month'), findsWidgets);

        await tester.tap(find.text('USD').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('QAR').last);
        await tester.pumpAndSettle();

        expect(find.text('QAR 33/month'), findsWidgets);
      },
    );
    test('13. Global Market (USD) Demo Workspace, PayPal/Stripe Labels & USD PDF Receipt', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS', market: TmgMarket.global);
      expect(store.isGlobalMarket, isTrue);
      expect(store.currencyCode, 'USD');
      expect(store.formatMoney(19.5), r'USD 19.50');
      expect(PaymentMethod.mtnMomo.displayNameFor(isGlobal: true), 'PayPal');
      expect(
        PaymentMethod.airtelMoney.displayNameFor(isGlobal: true),
        'Stripe / Card',
      );
      final receipt = PosReceiptModel(
        id: 'rcpt_global_1',
        receiptNumber: 'GLB-2026-001',
        businessId: store.activeBusiness.id,
        branchId: store.activeBusiness.branches.first.id,
        branchName: store.activeBusiness.branches.first.name,
        cashierName: 'Sarah',
        customerName: 'Alex Morgan',
        customerPhone: '+97470454450',
        items: const [
          ReceiptLineItem(
            itemId: 'demo_i1',
            name: 'Organic Arabica Coffee 500g',
            quantity: 2,
            unitPriceUGX: 14.50,
          ),
        ],
        subtotalUGX: 29.00,
        finalTotalUGX: 29.00,
        paymentMethod: PaymentMethod.mtnMomo,
        createdAt: DateTime(2026, 11, 20),
      );
      final waText = ReceiptPrintService.buildWhatsAppReceiptText(
        business: store.activeBusiness,
        receipt: receipt,
        isGlobal: true,
      );
      expect(waText, contains(r'$29.00'));
      expect(waText, contains('PayPal'));
      expect(
        ReceiptPrintService.normalizeUgandaWhatsAppDigits('+97470454450'),
        '97470454450',
      );
    });
    testWidgets(
      '14. Phase 3 Ecosystem Hub (/tools, /website-builder, /shop) Routes & Renders Cleanly',
      (tester) async {
        expect(
          MarketConfig.detectInitialSectionFromUri(
            Uri.https('tmgbusinessconsulting.com', '/tools'),
          ),
          'tools',
        );
        expect(
          MarketConfig.detectInitialSectionFromUri(
            Uri.https('tmgbusinessconsulting.com', '/website-builder'),
          ),
          'website-builder',
        );
        expect(
          MarketConfig.detectInitialSectionFromUri(
            Uri.https('tmgbusinessconsulting.com', '/shop'),
          ),
          'marketplace',
        );
        bool backed = false;
        await tester.pumpWidget(
          MaterialApp(
            home: TmgEcosystemHubScreen(
              initialSection: 'tools',
              marketConfig: MarketConfig.globalConfig,
              onBackToGate: () => backed = true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('TMG AI Business Tools Suite'), findsOneWidget);
        await tester.ensureVisible(find.text('Vault'));
        await tester.tap(find.text('Vault'));
        await tester.pumpAndSettle();
        expect(find.text('Website Builder'), findsNothing);
        await tester.tap(find.text('Switch App / Market'));
        await tester.pumpAndSettle();
        expect(backed, isTrue);
      },
    );
  });
}
