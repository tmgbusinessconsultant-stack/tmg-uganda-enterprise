import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/executive_governance_center_screen.dart';
import 'package:tmg_app/features/enterprise/enterprise_sso_screen.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/backup/backup_service.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/governance/executive_governance_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('v3.26 Executive Governance Center & Health Score', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v326_gov_');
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
    test('1. Evaluates Business Health Score, Backup Audit Status & Attention Items', () async {
      expect(
        BosGovernanceGuard.pillarForRoute('executive_governance'),
        equals(BosModule.settings),
      );
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;
      ApprovalWorkflowEngine.submitApprovalRequest(
        store: store,
        branchId: branchId,
        domain: ApprovalDomain.expense,
        title: 'Generator Overhaul Budget',
        amount: 1200000,
      );
      await BackupService.createEncryptedBackupFileContent(store);
      final snap = await ExecutiveGovernanceEngine.evaluate(store);
      expect(snap.pendingApprovals, equals(1));
      expect(snap.lastBackupAt, isNotNull);
      expect(snap.healthScore, inInclusiveRange(80, 95));
      expect(
        snap.attentionToday.any((s) => s.contains('governance approval')),
        isTrue,
      );
    });
    testWidgets(
      '2. ExecutiveGovernanceCenterScreen renders Business Health Score, 6 Governance Cards & Instant Backup button',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(
            home: ExecutiveGovernanceCenterScreen(
              store: store,
              branchId: 'ALL',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Executive Governance Center'), findsOneWidget);
        expect(find.text('BUSINESS HEALTH SCORE'), findsOneWidget);
        expect(find.text('What Needs My Attention Today:'), findsOneWidget);
        expect(find.text('Procurement'), findsOneWidget);
        expect(find.text('Assets'), findsOneWidget);
        expect(find.text('CRM Pipeline'), findsOneWidget);
        expect(find.text('Approvals'), findsOneWidget);
        expect(find.text('Run Instant Encrypted Backup'), findsOneWidget);
      },
    );
    testWidgets(
      '3. Security & APIs Corporate SSO entry opens the demo SSO screen',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        await tester.pumpWidget(
          MaterialApp(
            home: ExecutiveGovernanceCenterScreen(
              store: store,
              branchId: 'ALL',
              initialSection: 'security',
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Corporate SSO'),
          400,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Enterprise SSO - DEMO'), findsOneWidget);
        await tester.ensureVisible(find.text('Corporate SSO'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Corporate SSO'));
        await tester.pumpAndSettle();
        expect(find.byType(EnterpriseSsoScreen), findsOneWidget);
        expect(
          find.text('DEMO / NOT CONNECTED TO AN IDENTITY PROVIDER'),
          findsOneWidget,
        );
      },
    );
  });
}
