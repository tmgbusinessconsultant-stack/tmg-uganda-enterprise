import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/governance/tenant_data_context.dart';
import 'package:tmg_app/features/dashboard/import/data_fabric_import_hub.dart';
import 'package:tmg_app/features/dashboard/widgets/ask_business_copilot_card.dart';
import 'package:tmg_app/features/dashboard/widgets/ceo_cockpit_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/graph/business_graph_engine.dart';

void main() {
  late TenantDataContext tenant;

  setUp(() {
    tenant = TenantDataContext(
      businessId: 'biz_lusail_01',
      workspaceId: 'ws_lusail_01',
      countryCode: 'QA',
      currencyCode: 'QAR',
      actorRole: 'CEO',
      featureFlags: IntelligenceFeatureFlags.forPlan('Enterprise Plan'),
    );
  });

  testWidgets(
    'CeoCockpitScreen renders KPIs, switches roles, and recalculates forecast on What-If slider',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final biz = BusinessModel(
        id: 'biz_lusail_01',
        bossName: 'Tariq Al-Mansoori',
        businessName: 'Lusail Roasters',
        phone: '+97470454450',
        bossPin: '1234',
        businessType: BusinessType.restaurant,
        currencyCode: 'QAR',
        planName: 'Enterprise Plan',
        monthlyFeeUGX: 499.0,
        amountPaidUGX: 499.0,
        branches: [
          BranchModel(
            id: 'b_lusail',
            name: 'Lusail',
            openTime: '07:00',
            closeTime: '23:00',
            workers: [],
          ),
        ],
      );

      final items = [
        CatalogItemModel(
          id: 'item_latte',
          branchId: 'b_lusail',
          name: 'Spanish Latte',
          category: 'Beverages',
          costPriceUGX: 8.0,
          sellingPriceUGX: 25.0,
          stockQty: 100,
          unitsSold: 40,
        ),
      ];

      final receipts = <PosReceiptModel>[
        PosReceiptModel(
          id: 'rec_1',
          receiptNumber: 'INV-1001',
          businessId: 'biz_lusail_01',
          branchId: 'b_lusail',
          branchName: 'Lusail',
          cashierName: 'Amina',
          customerName: 'Corporate Client A',
          paymentMethod: PaymentMethod.bankCard,
          subtotalUGX: 250.0,
          finalTotalUGX: 250.0,
          currencyCode: 'QAR',
          createdAt: DateTime.now(),
          items: const [
            ReceiptLineItem(
              itemId: 'item_latte',
              name: 'Spanish Latte',
              category: 'Beverages',
              quantity: 10,
              unitPriceUGX: 25.0,
            ),
          ],
        ),
      ];

      final graph = BusinessGraphEngine.buildGraph(
        tenant: tenant,
        business: biz,
        internalRecords: const <DailyRecordModel>[],
        internalItems: items,
        internalReceipts: receipts,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CeoCockpitScreen(
            tenant: tenant,
            businessName: 'Lusail Roasters',
            graph: graph,
            ownerPhone: '+97470454450',
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('CEO Cockpit'), findsOneWidget);
      expect(find.textContaining('CEO VIEW'), findsOneWidget);

      // Switch role to BOARD and verify dynamic role banner updates
      await tester.tap(find.widgetWithText(ChoiceChip, 'BOARD'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('BOARD VIEW'), findsOneWidget);

      // Drag Retail Price Adjustment slider and verify percentage indicator updates from +0.0%
      expect(find.textContaining('+0.0%'), findsWidgets);
      final priceSlider = find.byType(Slider).first;
      await tester.drag(priceSlider, const Offset(100, 0));
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.textContaining('+0.0%'),
        findsNWidgets(2),
      ); // Only the other 2 sliders remain at +0.0%

      // Reset sliders and verify all 3 return to +0.0%
      await tester.tap(find.text('Reset'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('+0.0%'), findsNWidgets(3));

      // Verify AskBusinessCopilotCard is mounted and answers a starter prompt with citations
      expect(find.byType(AskBusinessCopilotCard), findsOneWidget);
      final taxChip = find.text('VAT & tax exposure');
      await tester.ensureVisible(taxChip);
      await tester.tap(taxChip);
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.textContaining('Statutory Tax Exposure (QA)'),
        findsOneWidget,
      );

      // Also verify typed TextField + Ask button flow
      final copilotInput = find.byType(TextField);
      await tester.ensureVisible(copilotInput);
      await tester.enterText(copilotInput, 'Compare branch revenue');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Ask'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.textContaining('Top Performing Branch: Lusail'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'DataFabricImportHub mounts cleanly and renders import controls',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DataFabricImportHub(tenant: tenant),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(DataFabricImportHub), findsOneWidget);
      expect(find.byIcon(Icons.upload_file), findsWidgets);
    },
  );
}
