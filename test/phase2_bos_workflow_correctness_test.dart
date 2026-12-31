import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/enterprise/bos_enterprise_workspace_screen.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase2_bos_workflow_');
    Hive.init(dir.path);
  });

  setUp(() {
    ProcurementEngine.clearForTest();
    AssetMaintenanceEngine.clearForTest();
    CrmPipelineEngine.clearForTest();
    ApprovalWorkflowEngine.clearForTest();
  });

  group('TMG-EP03 Phase 2: BOS Business Workflow Correctness (TMG-014 to TMG-021)', () {
    testWidgets(
      'TMG-015/016: PR dialog rejects invalid inputs, requires explicit supplier, and does not auto-fabricate default supplier',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final biz = store.activeBusiness;
        store.allSuppliers.removeWhere((s) => s.businessId == biz.id);

        await tester.pumpWidget(
          MaterialApp(
            home: BosEnterpriseWorkspaceScreen(
              store: store,
              branchId: 'ALL',
              initialTab: BosEnterpriseTab.procurement,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('new_purchase_request_btn')));
        await tester.pumpAndSettle();

        // Attempt submit with empty fields -> blocked with error
        await tester.enterText(
          find.byKey(const Key('pr_item_name_field')),
          'Industrial Thermal Paper',
        );
        await tester.enterText(find.byKey(const Key('pr_qty_field')), '-5');
        await tester.enterText(find.byKey(const Key('pr_unit_cost_field')), '0');
        await tester.tap(find.byKey(const Key('submit_pr_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pr_validation_error_text')), findsOneWidget);
        expect(ProcurementEngine.requisitionsForBusiness(biz.id), isEmpty);

        // Fix numeric inputs + register explicit supplier -> succeeds
        await tester.enterText(find.byKey(const Key('pr_qty_field')), '20');
        await tester.enterText(find.byKey(const Key('pr_unit_cost_field')), '4500');
        await tester.enterText(
          find.byKey(const Key('pr_new_supplier_name_field')),
          'Doha Office Supplies',
        );
        await tester.enterText(
          find.byType(TextField).at(1),
          '55123456',
        );
        await tester.tap(find.byKey(const Key('submit_pr_btn')));
        await tester.pumpAndSettle();

        final reqs = ProcurementEngine.requisitionsForBusiness(biz.id);
        expect(reqs.length, 1);
        expect(reqs.first.supplierName, 'Doha Office Supplies');
        expect(reqs.first.totalAmount, 90000);
      },
    );

    testWidgets(
      'TMG-017/018: Asset registration & work order completion validate and record actual entered costs',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final biz = store.activeBusiness;

        await tester.pumpWidget(
          MaterialApp(
            home: BosEnterpriseWorkspaceScreen(
              store: store,
              branchId: 'ALL',
              initialTab: BosEnterpriseTab.assets,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('register_asset_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('asset_name_field')),
          'Cold Room Chiller A1',
        );
        await tester.enterText(
          find.byKey(const Key('asset_purchase_cost_field')),
          'abc',
        );
        await tester.tap(find.byKey(const Key('confirm_register_asset_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('asset_validation_error_text')), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('asset_purchase_cost_field')),
          '12000',
        );
        await tester.tap(find.byKey(const Key('confirm_register_asset_btn')));
        await tester.pumpAndSettle();

        final assets = AssetMaintenanceEngine.assetsForBusiness(biz.id);
        expect(assets.length, 1);

        // Log service and complete with actual entered repair cost (not hardcoded 50000)
        await tester.tap(find.text('Log Service'));
        await tester.pumpAndSettle();

        final ticket = AssetMaintenanceEngine.ticketsForBusiness(biz.id).first;
        await tester.tap(find.byKey(ValueKey('complete_ticket_btn_${ticket.id}')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('maintenance_actual_cost_field')),
          '350',
        );
        await tester.tap(find.byKey(const Key('confirm_complete_work_order_btn')));
        await tester.pumpAndSettle();

        expect(
          AssetMaintenanceEngine.assetsForBusiness(biz.id).first.totalMaintenanceCost,
          350,
        );
      },
    );

    testWidgets(
      'TMG-019/020: CRM dialog validates phone & deal value, and stage action displays accurate label',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final biz = store.activeBusiness;

        await tester.pumpWidget(
          MaterialApp(
            home: BosEnterpriseWorkspaceScreen(
              store: store,
              branchId: 'ALL',
              initialTab: BosEnterpriseTab.crm,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('add_crm_lead_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('crm_lead_name_field')),
          'Al Khor Logistics',
        );
        await tester.enterText(
          find.byKey(const Key('crm_deal_value_field')),
          '25000',
        );
        // Short invalid phone -> rejected
        await tester.enterText(find.byType(TextField).at(1), '123');
        await tester.tap(find.byKey(const Key('confirm_save_lead_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('crm_validation_error_text')), findsOneWidget);

        // Valid phone -> succeeds
        await tester.enterText(find.byType(TextField).at(1), '55998877');
        await tester.tap(find.byKey(const Key('confirm_save_lead_btn')));
        await tester.pumpAndSettle();

        final lead = CrmPipelineEngine.opportunitiesForBusiness(biz.id).first;
        expect(find.text('Mark Quote Sent'), findsOneWidget);
        expect(find.text('Send WhatsApp Quote'), findsNothing);

        await tester.tap(find.byKey(ValueKey('mark_quote_sent_btn_${lead.id}')));
        await tester.pumpAndSettle();
        expect(
          CrmPipelineEngine.opportunitiesForBusiness(biz.id).first.stage,
          CrmLeadStage.quoteSent,
        );
      },
    );
  });
}

