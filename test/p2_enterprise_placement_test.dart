import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/services/enterprise/enterprise_p2_engine.dart';
import 'package:tmg_app/services/monitoring/app_telemetry_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
import 'package:tmg_app/widgets/admin_audit_health_center.dart';
import 'package:tmg_app/widgets/boss_enterprise_bi_and_docs_card.dart';
void main() {
setUpAll(() {
final dir = Directory.systemTemp.createTempSync('tmg_p2_hive_');
Hive.init(dir.path);
});
group('P2/P3 Enterprise Expansion — Live Telemetry, Compliance Audit & Document Collaboration', () {
test('1. Live CurrencyService.convert & TmgStore.recordSale emit real telemetry traces & audit logs', () async {
final beforeFxCount = AppTelemetryService.traces['currency_convert']?.count ?? 0;
final usd = CurrencyService.convert(3700, 'UGX', 'USD');
expect(usd, greaterThan(0));
expect(AppTelemetryService.traces['currency_convert']!.count, greaterThan(beforeFxCount));
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
final branchId = store.activeBusiness.branches.first.id;
store.recordSale(branchId: branchId, salesUGX: 50000, expensesUGX: 10000, workerName: 'Cashier Alice');
expect(AppTelemetryService.traces.containsKey('checkout_transaction'), isTrue);
store.adminUpdatePrice(75000, '01 Jan 2027', businessId: store.activeBusiness.id);
store.toggleBlockShop(businessId: store.activeBusiness.id);
final logs = await AuditLogService.recentLogs(limit: 20);
expect(logs.any((l) => l.action == AuditEvents.saleCreated), isTrue);
expect(logs.any((l) => l.action == AuditEvents.priceChanged), isTrue);
expect(logs.any((l) => l.action == 'USER_SUSPENDED'), isTrue);
});
test('2. Document Workspace Phase 3 supports Worker Signature Submission, Comments & Multi-Approver Chain', () {
EnterpriseP2Engine.updateGlobalSecurityPolicy(
mfaRequired: true,
timeoutMinutes: 15,
trustedDeviceOnly: true,
);
expect(EnterpriseP2Engine.enforceGlobalMfa, isTrue);
expect(EnterpriseP2Engine.sessionTimeoutMinutes, 15);
final submitted = EnterpriseP2Engine.submitSignedDocumentFromWorker(
businessId: 'biz_phase3_docs',
title: 'Daily Vault Reconciliation',
category: 'Branch Operations',
workerName: 'Supervisor Sam',
signatureText: 'SAM-PIN-OK',
);
expect(submitted.status, 'PENDING_APPROVAL');
expect(submitted.workerSignature, contains('Supervisor Sam'));
final commented = EnterpriseP2Engine.addDocumentComment(
docId: submitted.docId,
authorName: 'Managing Director',
authorRole: 'BOSS',
message: 'Verified cash count.',
);
expect(commented.comments.length, 1);
final approved = EnterpriseP2Engine.approveAndSignDocument(
docId: submitted.docId,
signerName: 'Jane Director',
);
expect(approved.status, 'APPROVED');
expect(approved.signedBy, 'Jane Director');
expect(approved.version, 2);
expect(approved.versionHistory.length, 2);
});
testWidgets('3. AdminAuditAndHealthCenter renders Crashlytics, Live Traces, Security Policies & Audit Logs strictly on Admin side', (tester) async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'TMG_ADMIN');
await tester.pumpWidget(
MaterialApp(
home: Scaffold(
body: SingleChildScrollView(
child: AdminAuditAndHealthCenter(store: store),
),
),
),
);
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('ADMIN CRASHLYTICS, PERFORMANCE & OBSERVABILITY'), findsOneWidget);
expect(find.textContaining('PLATFORM SECURITY POLICIES & ACTIVE SESSIONS'), findsOneWidget);
expect(find.text('Crash-Free Users'), findsOneWidget);
expect(find.text('Crash-Free Sessions'), findsOneWidget);
});
testWidgets('4. BossEnterpriseBiAndDocsCard renders BI Forecasting, Diff & Notes, Guest Portal & Approvals without Admin Crashlytics', (tester) async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
await tester.pumpWidget(
MaterialApp(
home: Scaffold(
body: SingleChildScrollView(
child: BossEnterpriseBiAndDocsCard(
store: store,
businessId: 'biz_boss_p3',
businessName: 'TMG Logistics',
totalSales: 12000000,
totalExpenses: 4000000,
recordCount: 10,
workerCount: 4,
),
),
),
),
);
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('EXECUTIVE BI FORECASTING & DOCUMENT APPROVALS'), findsOneWidget);
expect(find.text('30-Day Sales Forecast'), findsOneWidget);
expect(find.text('Approve & Sign'), findsOneWidget);
expect(find.text('Guest Portal'), findsWidgets);
expect(find.textContaining('ADMIN CRASHLYTICS'), findsNothing);
});
});
}

