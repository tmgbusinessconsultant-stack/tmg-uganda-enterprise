import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/enterprise_reporting_hub_screen.dart';
import 'package:tmg_app/services/analytics/enterprise_reporting_engine.dart';
import 'package:tmg_app/services/assets/asset_maintenance_engine.dart';
import 'package:tmg_app/services/customers/crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/approval_workflow_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('v3.32 Enterprise Reporting Hub & Board-Level Exports', () {
    setUpAll(() async {
      final dir = Directory.systemTemp.createTempSync('tmg_v332_rep_');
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

    test('1. Generates all 6 Board Report Packs and exports valid CSV, JSON & DOCX payloads', () async {
      expect(
        BosGovernanceGuard.pillarForRoute('enterprise_reporting_hub'),
        equals(BosModule.documents),
      );

      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;

      CrmPipelineEngine.createLead(
        store: store,
        branchId: branchId,
        contactName: 'Pearl Engineering Group',
        phone: '0772111222',
        estimatedValue: 9500000,
      );

      for (final pack in EnterpriseReportPack.values) {
        final doc = await EnterpriseReportingEngine.generate(
          store: store,
          pack: pack,
        );
        expect(doc.summaryKpis.isNotEmpty, isTrue);

        final csv = EnterpriseReportingEngine.buildReportCsv(doc);
        expect(csv, contains(pack.title));

        final jsonStr = EnterpriseReportingEngine.buildReportJson(doc);
        final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        expect(decoded['reportPack'], equals(pack.name));

        final docx = EnterpriseReportingEngine.buildReportDocxContent(doc);
        expect(docx, contains('TMG ENTERPRISE'));
      }
    });

    testWidgets(
      '2. EnterpriseReportingHubScreen renders Report Packs & PDF/CSV/JSON/DOCX export buttons',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');

        await tester.pumpWidget(
          MaterialApp(home: EnterpriseReportingHubScreen(store: store)),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
        });
        await tester.pump();

        expect(find.text('Enterprise Reporting Hub'), findsOneWidget);
        expect(find.text('Executive Board Report'), findsWidgets);
        expect(find.text('Export PDF'), findsOneWidget);
        expect(find.text('Export CSV'), findsOneWidget);
        expect(find.text('Export JSON'), findsOneWidget);
        expect(find.text('Export DOCX'), findsOneWidget);
      },
    );
  });
}
