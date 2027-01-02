import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/device_intelligence/widgets/repair_job_ticket_sheet.dart';
import 'package:tmg_app/features/onboarding/first_run_wizard_sheet.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
import 'package:tmg_app/widgets/tmg_role_settings_sheet.dart';

void main() {
  testWidgets(
    'Phase 12 Gate 1: Industry Migration Dialog blocks on Cancel and migrates + audits on Approve',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.registerNewClient(
        bossName: 'Doha Retail Hub',
        phone: '+97470454450',
        type: BusinessType.retail,
        planName: 'Business Plan',
        feeUGX: 0,
        currencyCode: 'QAR',
        branchName: 'West Bay Branch',
        openTime: '08:00',
        closeTime: '22:00',
        managerName: 'Cashier 1',
        managerPin: '7492',
        bossPin: '4829',
      );
      store.currentUserRole = 'BOSS';
      store.loggedInUserName = 'Tariq Al-Mansoor';

      store.addCatalogItem(
        CatalogItemModel(
          id: 'itm_p12_1',
          businessId: store.activeBusiness.id,
          branchId: store.activeBusiness.branches.first.id,
          name: 'Bottled Water 500ml',
          category: 'Beverages',
          sellingPriceUGX: 2.0,
          currencyCode: 'QAR',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TmgRoleSettingsSheet(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      expect(store.activeBusiness.businessType, BusinessType.retail);

      // Open the Business Sector dropdown and select Pharmacy
      final sectorDropdown = find.byType(DropdownButtonFormField<BusinessType>);
      expect(sectorDropdown, findsOneWidget);
      await tester.tap(sectorDropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Pharmacy').last);
      await tester.pumpAndSettle();

      // Verify Migration Review Dialog appears with impact summary
      expect(find.text('Industry Sector Migration Review'), findsOneWidget);
      expect(find.textContaining('Active Catalog Items: 1'), findsOneWidget);

      // 1. Verify Cancel blocks migration
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(store.activeBusiness.businessType, BusinessType.retail);

      // 2. Re-select Pharmacy and tap Approve & Migrate
      await tester.tap(sectorDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Pharmacy').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Approve & Migrate'));
      await tester.pumpAndSettle();

      expect(store.activeBusiness.businessType, BusinessType.pharmacy);

      final logs = await AuditLogService.recentLogs(
        businessId: store.activeBusiness.id,
      );
      expect(logs.any((l) => l.action == 'INDUSTRY_SECTOR_MIGRATED'), isTrue);
    },
  );

  testWidgets(
    'Phase 12 Gate 2: FirstRunOnboardingWizard preserves Business Name, Owner Name & Sector Metadata',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => FirstRunOnboardingWizard.show(
                    ctx,
                    store: store,
                    marketConfig: MarketConfig.uganda(),
                  ),
                  child: const Text('Open Wizard'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Wizard'));
      await tester.pumpAndSettle();

      // Step 1: Enter Business Name & select Pharmacy
      await tester.enterText(
        find.widgetWithText(TextField, 'Business / Organization Name *'),
        'Al-Shifa Care Pharmacy',
      );
      await tester.tap(find.byType(DropdownButtonFormField<BusinessType>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Pharmacy').last);
      await tester.pumpAndSettle();

      // Verify dynamic sector blueprint card updated to Pharmacy
      expect(
        find.textContaining('Pharmacy / Drug Shop / Clinic Command Center'),
        findsOneWidget,
      );

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 2: Enter Owner Name & Phone
      await tester.enterText(
        find.widgetWithText(TextField, 'Owner / Executive Full Name *'),
        'Dr. Amina Hassan',
      );
      await tester.enterText(find.byType(TextField).at(1), '+256772123456');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 3: Enter Owner PIN & Staff PIN
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), '8492');
      await tester.enterText(textFields.at(2), '5931');

      await tester.ensureVisible(find.text('Launch Workspace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Launch Workspace'));
      await tester.pumpAndSettle();

      expect(store.activeBusiness.businessName, 'Al-Shifa Care Pharmacy');
      expect(store.activeBusiness.bossName, 'Dr. Amina Hassan');
      expect(store.loggedInUserName, 'Dr. Amina Hassan');
      expect(store.activeBusiness.businessType, BusinessType.pharmacy);
    },
  );

  testWidgets(
    'Phase 12 Gate 3: RepairJobTicketSheet renders responsive intake and creates ticket with metadata',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RepairJobTicketSheet(store: store, branchId: branchId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('New Ticket'));
      await tester.pumpAndSettle();

      expect(find.text('New Repair Intake Ticket'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Customer Name *'),
        'Khalid Omar',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Device Model *'),
        'Samsung Galaxy S24 Ultra',
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      final submitBtn = find.byType(ElevatedButton).last;
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('Khalid Omar'), findsOneWidget);
      expect(find.textContaining('Samsung Galaxy S24 Ultra'), findsOneWidget);
    },
  );
}
