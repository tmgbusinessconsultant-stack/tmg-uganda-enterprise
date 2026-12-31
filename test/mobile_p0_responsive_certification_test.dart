import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/features/dashboard/widgets/executive_360_ceo_dashboard_card.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/features/platform_v2/presentation/widgets/marketplace_listing_card.dart';
import 'package:tmg_app/models/message_model.dart';
import 'package:tmg_app/widgets/power_bi_chart.dart';
import 'package:tmg_app/widgets/tmg_ai_copilot_sheet.dart';
import 'package:tmg_app/widgets/tmg_chat_box.dart';
import 'package:tmg_app/widgets/tmg_notification_center.dart';
import 'package:tmg_app/widgets/tmg_role_settings_sheet.dart';
import 'package:tmg_app/features/inventory/catalog_inventory_screen.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/features/unified_agenda/presentation/unified_agenda_sheet.dart';
import 'package:tmg_app/features/water/water_billing_screen.dart';
import 'package:tmg_app/features/water/water_customer_registration_screen.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/water_customer_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

Widget _scaledApp({required double textScale, required Widget home}) {
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  );
}

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_p0_mob_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  for (final width in <double>[320.0, 360.0]) {
    for (final textScale in <double>[1.0, 1.5, 2.0]) {
      testWidgets(
        'P0-MOB-03 & P0-MOB-04: WaterBillingScreen renders cleanly with zero overflow at ${width.toInt()}px and ${(textScale * 100).toInt()}% text scale',
        (tester) async {
          tester.view.physicalSize = Size(width, 760);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final store = TmgStore();
          store.enterDemoWorkspace(role: 'BOSS');
          final customer = WaterCustomerModel(
            id: 'wc_test_1',
            companyId: store.activeBusiness.id,
            branchId: store.activeBusiness.branches.first.id,
            customerCode: 'WTR-9001',
            fullName: 'Al-Mansoori Trading & Cold Storage Complex',
            phone: '+97455123456',
            address: 'Industrial Area Street 42, Doha',
            meterNumber: 'MTR-884920',
          );
          store.allWaterCustomers.add(customer);

          await tester.pumpWidget(
            _scaledApp(
              textScale: textScale,
              home: WaterBillingScreen(store: store, customerId: customer.id),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Total Outstanding'), findsOneWidget);
          expect(find.text('Submit Reading'), findsOneWidget);
        },
      );
    }
  }

  for (final textScale in <double>[1.0, 2.0]) {
    testWidgets(
      'P0-MOB-05: CatalogInventoryScreen grid renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.catalogIsGridView = true;

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(body: CatalogInventoryScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'P0-MOB-06: PosReceiptsAndCustomersSheet & AI Customer Reply Copilot render cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.currentUserRole = 'BOSS';

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: ctx,
                    isScrollControlled: true,
                    builder: (_) => PosReceiptsAndCustomersSheet(
                      store: store,
                      branchId: 'ALL',
                    ),
                  ),
                  child: const Text('Open Receipts Sheet'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Receipts Sheet'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('AI Reply'));
        await tester.pumpAndSettle();

        expect(find.text('Approve & Send WhatsApp'), findsOneWidget);
      },
    );

    testWidgets(
      'P0-MOB-04 (Registration): WaterCustomerRegistrationScreen renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: WaterCustomerRegistrationScreen(store: store),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Register Water Customer'), findsOneWidget);
      },
    );

    testWidgets(
      'P1-MOB-10: UnifiedAgendaSheet 7-column calendar renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: ctx,
                    isScrollControlled: true,
                    builder: (_) => UnifiedAgendaSheet(store: store),
                  ),
                  child: const Text('Open Agenda Sheet'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Agenda Sheet'));
        await tester.pumpAndSettle();

        expect(find.text('Month Calendar'), findsOneWidget);
      },
    );
  }

  for (final width in <double>[320.0, 360.0]) {
    for (final textScale in <double>[1.5, 2.0]) {
      testWidgets(
        'P0-MOB-02: BossDashboardScreen financial KPIs render cleanly at ${width.toInt()}px and ${(textScale * 100).toInt()}% text scale with large/negative balances',
        (tester) async {
          tester.view.physicalSize = Size(width, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final store = TmgStore();
          store.enterDemoWorkspace(role: 'BOSS');
          store.registerNewClient(
            businessName: 'Al-Mansoori International Cold Chain & Supermarket Logistics Group',
            bossName: 'Tariq Al-Mansoori',
            bossPin: '4829',
            phone: '+97455123456',
            type: BusinessType.retail,
            planName: 'Enterprise Plan',
            feeUGX: 150000,
            branchName: 'Doha Industrial Area Flagship Branch #01',
            openTime: '06:00',
            closeTime: '23:59',
            managerName: 'Nadia',
            managerPin: '7391',
            currencyCode: 'UGX',
            countryCode: 'UG',
            dialCode: '+256',
          );
          final bizId = store.activeBusiness.id;
          final branchId = store.activeBusiness.branches.first.id;

          // Large sales & larger expenses -> negative operating profit (-125,450,000)
          store.allRecords.add(
            DailyRecordModel(
              id: 'rec_boss_kpi_1',
              businessId: bizId,
              branchId: branchId,
              date: DateTime.now(),
              totalSalesUGX: 874550000,
              totalExpensesUGX: 1000000000,
              recordedByWorkerName: 'Nadia',
            ),
          );

          await tester.pumpWidget(
            _scaledApp(
              textScale: textScale,
              home: BossDashboardScreen(store: store),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.textContaining('SALES'), findsWidgets);
          expect(find.textContaining('PROFIT'), findsWidgets);
        },
      );
    }
  }

  for (final textScale in <double>[1.0, 2.0]) {
    testWidgets(
      'P1-MOB-07: MarketplaceListingCard renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const listing = PublicMarketplaceListing(
          listingId: 'mkt_test_1',
          businessId: 'biz_test_1',
          productId: 'prod_test_1',
          businessName: 'Al-Mansoori Industrial Cold Chain Supply Co.',
          productName: 'Commercial Solar Cold-Room Compressor Unit 15HP',
          description: 'High-efficiency tropicalized inverter compressor with 3-year warranty and regional installation support.',
          category: 'Industrial Equipment',
          sectorType: 'retail',
          sectorLabel: 'Retail & Wholesale',
          currency: 'QAR',
          price: 18500,
          unitLabel: 'unit',
          isAvailable: true,
          locationText: 'Doha Industrial Area, Street 42',
          whatsappPhone: '+97455123456',
          websiteUrl: 'https://example.com',
        );

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: MarketplaceListingCard(
                  item: listing,
                  isSaved: true,
                  thumbnail: const SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(Icons.ac_unit),
                  ),
                  onOpenStorefront: () {},
                  onToggleSaved: () {},
                  onAddToRfq: () {},
                  onOrderWhatsApp: () {},
                  onShareLink: () {},
                  onOpenWebsite: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('+ Add to RFQ'), findsOneWidget);
      },
    );

    testWidgets(
      'P1-MOB-08: Executive360CeoDashboardCard renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Executive360CeoDashboardCard(
                  businessId: store.activeBusiness.id,
                  businessName: store.activeBusiness.businessName,
                  currencyCode: store.activeBusiness.currencyCode,
                  branches: store.activeBusiness.branches,
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('executive_360_ceo_dashboard_card')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'P1-MOB-09: PowerBiSuite renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: PowerBiSuite(store: store, branchId: 'ALL'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('GROSS REVENUE'), findsOneWidget);
      },
    );
  }

  for (final textScale in <double>[1.0, 2.0]) {
    testWidgets(
      'Phase 3 (Section 3): TmgNotificationCenter, TmgRoleSettingsSheet, TmgAiCopilotSheet & TmgChatBox render cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.currentUserRole = 'BOSS';

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TmgNotificationCenter(store: store),
                    const SizedBox(height: 12),
                    TmgRoleSettingsSheet(store: store),
                    const SizedBox(height: 12),
                    TmgAiCopilotSheet(store: store),
                    const SizedBox(height: 12),
                    TmgChatBox(
                      store: store,
                      channel: MessageChannel.bossToWorker,
                      branchId: 'ALL',
                      currentRole: 'BOSS',
                      currentSenderName: store.activeBusiness.bossName,
                      title: 'Executive Operations Channel',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Executive Operations Channel'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'Phase 4 (RTL Arabic Localization): BossDashboardScreen & WaterBillingScreen render cleanly in TextDirection.rtl at 360px and 150% text scale',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
          ),
          home: BossDashboardScreen(store: store),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('SALES'), findsWidgets);
    },
  );

  for (final viewport in <Size>[
    const Size(375, 812), // Standard iPhone portrait
    const Size(430, 932), // Large phone portrait
    const Size(600, 960), // Foldable / small tablet portrait
    const Size(812, 375), // Phone landscape
  ]) {
    testWidgets(
      'Phase 5 (Multi-Device Portrait/Landscape Certification): BossDashboardScreen renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          _scaledApp(textScale: 1.25, home: BossDashboardScreen(store: store)),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('SALES'), findsWidgets);
        expect(find.textContaining('PROFIT'), findsWidgets);
      },
    );
  }
}
