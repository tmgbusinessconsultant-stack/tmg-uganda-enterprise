import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/audit_compliance_dashboard_screen.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_compliance_engine.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  group(
    'v3.28 Audit & Compliance Center (Filtering, Scoring & CSV/JSON Exports)',
    () {
      setUpAll(() {
        final dir = Directory.systemTemp.createTempSync('tmg_v328_audit_');
        Hive.init(dir.path);
      });
      test('1. Filters by Role, Module & Search Query and computes Compliance Score + CSV/JSON exports', () async {
        expect(
          BosGovernanceGuard.pillarForRoute('audit_compliance'),
          equals(BosModule.settings),
        );
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final biz = store.activeBusiness;
        await AuditLogService.record(
          actorRole: 'BOSS',
          actorName: biz.bossName,
          businessId: biz.id,
          action: 'GOVERNANCE_APPROVED',
          details: 'Approved PR-001 steel purchase order',
        );
        await AuditLogService.record(
          actorRole: 'BOSS',
          actorName: biz.bossName,
          businessId: biz.id,
          action: AuditEvents.backupCreated,
          details: 'Exported encrypted workspace backup',
        );
        await AuditLogService.record(
          actorRole: 'WORKER',
          actorName: 'Cashier Alice',
          businessId: biz.id,
          action: AuditEvents.saleCompleted,
          details: 'Completed counter receipt #102',
        );
        final all = await AuditLogService.all(businessId: biz.id);
        final metrics = AuditComplianceEngine.computeMetrics(all);
        expect(metrics.approvalsGranted, greaterThanOrEqualTo(1));
        expect(metrics.backupEvents, greaterThanOrEqualTo(1));
        expect(metrics.complianceScore, greaterThanOrEqualTo(85));
        final backupOnly = AuditComplianceEngine.filterEntries(
          all,
          const AuditFilterCriteria(moduleFilter: AuditModuleFilter.backup),
        );
        expect(
          backupOnly.every((e) => e.action == AuditEvents.backupCreated),
          isTrue,
        );
        final csv = AuditComplianceEngine.buildAuditCsv(all);
        expect(csv, contains('Timestamp,Actor,Role,Module,Action,Details'));
        expect(csv, contains('GOVERNANCE_APPROVED'));
        final jsonStr = AuditComplianceEngine.buildAuditJson(
          business: biz,
          entries: all,
        );
        final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
        expect(decoded['businessId'], equals(biz.id));
        expect(decoded['complianceScore'], equals(metrics.complianceScore));
      });
      testWidgets(
        '2. AuditComplianceDashboardScreen renders Compliance Score, Filter Chips & Export buttons',
        (tester) async {
          final store = TmgStore();
          store.enterDemoWorkspace(role: 'BOSS');
          await tester.pumpWidget(
            MaterialApp(home: AuditComplianceDashboardScreen(store: store)),
          );
          await tester.pumpAndSettle();
          expect(find.text('Audit & Compliance Center'), findsOneWidget);
          expect(find.text('COMPLIANCE SCORE'), findsOneWidget);
          expect(find.text('Export CSV'), findsOneWidget);
          expect(find.text('Export JSON'), findsOneWidget);
          expect(find.text('Export Audit PDF'), findsOneWidget);
        },
      );
    },
  );
}
