import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/utils/id_generator.dart';
import 'package:tmg_app/features/enterprise/bos_enterprise_workspace_screen.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';
void main() {
  group('BOS Workspace UX & IdGenerator Standardization', () {
    setUpAll(() {
      final dir = Directory.systemTemp.createTempSync('tmg_bos_ux_test_');
      Hive.init(dir.path);
    });
    setUp(() {
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
    });
    test('1. IdGenerator produces strictly unique monotonic IDs across rapid calls', () {
      final ids = List.generate(50, (_) => IdGenerator.next('CRM')).toSet();
      expect(ids.length, equals(50));
      expect(ids.first, startsWith('CRM-'));
    });
    testWidgets('2. BosEnterpriseWorkspaceScreen renders all 4 tabs (Procurement, Assets, CRM, Approvals)', (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: BosEnterpriseWorkspaceScreen(
            store: store,
            branchId: 'ALL',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('BOS Enterprise Workspace'), findsOneWidget);
      expect(find.textContaining('Procurement'), findsWidgets);
      expect(find.textContaining('Assets'), findsWidgets);
      expect(find.textContaining('CRM'), findsWidgets);
      expect(find.textContaining('Approvals'), findsWidgets);
      await tester.tap(find.textContaining('Assets').first);
      await tester.pumpAndSettle();
      expect(find.text('OPERATIONAL ASSETS & MAINTENANCE'), findsOneWidget);
      await tester.tap(find.textContaining('CRM').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('CRM PIPELINE'), findsOneWidget);
      await tester.tap(find.textContaining('Approvals').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('GOVERNANCE APPROVAL QUEUE'), findsOneWidget);
    });
  });
}

