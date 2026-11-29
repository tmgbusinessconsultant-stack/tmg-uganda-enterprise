import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/ai_executive_copilot_screen.dart';
import 'package:tmg_app/services/analytics/ai_executive_copilot_engine.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('v3.33 AI Executive Co-Pilot & Decision Support System', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v333_copilot_');
      Hive.init(dir.path);
      await EnterprisePersistenceService.initializeAndHydrate();
    });

    setUp(() async {
      await EnterprisePersistenceService.clearAllBoxesForTest();
      ProcurementEngine.clearForTest();
      AssetMaintenanceEngine.clearForTest();
      CrmPipelineEngine.clearForTest();
      ApprovalWorkflowEngine.clearForTest();
    });

    test('1. Generates Executive Briefing, detects risks/anomalies, and builds Board Narrative & DOCX', () async {
      expect(BosGovernanceGuard.pillarForRoute('ai_executive_copilot'), equals(BosModule.inspectorAi));

      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;

      // Trigger pending governance approval so risk detection flags it
      ApprovalWorkflowEngine.submitApprovalRequest(
        store: store,
        branchId: branchId,
        domain: ApprovalDomain.purchaseOrder,
        title: 'Urgent Cold-Chain Compressor PO',
        amount: 4500000,
      );

      final report = await AiExecutiveCopilotEngine.generateBriefing(store: store);
      expect(report.healthScore, inInclusiveRange(0, 100));
      expect(report.executiveSummary.isNotEmpty, isTrue);
      expect(report.insights.length, greaterThanOrEqualTo(4));
      expect(report.insights.any((i) => i.title.contains('Approval & Delivery Bottleneck')), isTrue);

      final narrative = report.toBoardNarrative();
      expect(narrative, contains('1. EXECUTIVE SUMMARY'));
      expect(narrative, contains('5. RECOMMENDED ACTIONS & ESTIMATED IMPACT'));

      final docx = report.toDocxHtml();
      expect(docx, contains('TMG ENTERPRISE — EXECUTIVE BOARD BRIEFING'));
    });

    testWidgets('2. AiExecutiveCopilotScreen renders Executive Briefing, Insights & Export Actions', (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');

      await tester.pumpWidget(
        MaterialApp(
          home: AiExecutiveCopilotScreen(store: store),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pump();

      expect(find.text('AI Executive Co-Pilot'), findsOneWidget);
      expect(find.text('EXECUTIVE BOARD BRIEFING'), findsOneWidget);
      expect(find.text('Export Briefing PDF'), findsOneWidget);
      expect(find.text('Export Board DOCX'), findsOneWidget);
      expect(find.text('Share Narrative'), findsOneWidget);
    });
  });
}
