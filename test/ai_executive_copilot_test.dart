import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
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
  group('v3.34 AI Executive Co-Pilot & 1-Click Action Execution', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v334_action_');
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
      expect(
        BosGovernanceGuard.pillarForRoute('ai_executive_copilot'),
        equals(BosModule.inspectorAi),
      );
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;
      ApprovalWorkflowEngine.submitApprovalRequest(
        store: store,
        branchId: branchId,
        domain: ApprovalDomain.purchaseOrder,
        title: 'Urgent Cold-Chain Compressor PO',
        amount: 4500000,
      );
      final report = await AiExecutiveCopilotEngine.generateBriefing(
        store: store,
      );
      expect(report.healthScore, inInclusiveRange(0, 100));
      expect(report.executiveSummary.isNotEmpty, isTrue);
      expect(report.insights.length, greaterThanOrEqualTo(4));
      expect(
        report.insights.any(
          (i) => i.title.contains('Approval & Delivery Bottleneck'),
        ),
        isTrue,
      );
      final narrative = report.toBoardNarrative();
      expect(narrative, contains('1. EXECUTIVE SUMMARY'));
      expect(narrative, contains('5. RECOMMENDED ACTIONS & ESTIMATED IMPACT'));
      final docx = report.toDocxHtml();
      expect(docx, contains('TMG ENTERPRISE — EXECUTIVE BOARD BRIEFING'));
    });
    test('2. Executes 1-Click AI Actions across Procurement PO, Approvals, Maintenance & CRM', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final bizId = store.activeBusiness.id;
      final branchId = store.activeBusiness.branches.first.id;
      ApprovalWorkflowEngine.submitApprovalRequest(
        store: store,
        branchId: branchId,
        domain: ApprovalDomain.expense,
        title: 'Generator Fuel & Calibration',
        amount: 850000,
        requestedBy: 'Branch Supervisor',
      );
      CrmPipelineEngine.createLead(
        store: store,
        branchId: branchId,
        contactName: 'Kampala Logistics Corp',
        phone: '0701999888',
        estimatedValue: 6200000,
      );
      final report = await AiExecutiveCopilotEngine.generateBriefing(
        store: store,
      );
      for (final insight in report.insights) {
        final outcome = await AiExecutiveCopilotEngine.executeInsightAction(
          store: store,
          insight: insight,
        );
        expect(outcome.success, isTrue);
        expect(outcome.referenceId.isNotEmpty, isTrue);
      }
      expect(
        ProcurementEngine.requisitionsForBusiness(bizId).isNotEmpty,
        isTrue,
      );
      expect(
        ApprovalWorkflowEngine.requestsForBusiness(bizId)
            .where((r) => r.status == ApprovalDecisionStatus.pending)
            .isEmpty,
        isTrue,
      );
      expect(
        AssetMaintenanceEngine.ticketsForBusiness(bizId).isNotEmpty,
        isTrue,
      );
    });
    testWidgets(
      '3. AiExecutiveCopilotScreen renders 1-Click Action Buttons & Execution Outcome Banner',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(home: AiExecutiveCopilotScreen(store: store)),
        );
        await tester.runAsync(() async {
          await Future.delayed(const Duration(milliseconds: 120));
        });
        await tester.pump();
        expect(find.text('AI Executive Co-Pilot'), findsOneWidget);
        expect(
          find.text('AUTOMATED INSIGHTS, RISKS & 1-CLICK EXECUTION'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.bolt), findsWidgets);
      },
    );
  });
}
