import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/enterprise/enterprise_p2_engine.dart';
import 'package:tmg_app/services/monitoring/app_telemetry_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/admin_audit_health_center.dart';
import 'package:tmg_app/widgets/boss_enterprise_bi_and_docs_card.dart';
void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_p2_hive_');
    Hive.init(dir.path);
  });

group('P2 Enterprise Expansion — Role-Scoped Placement & Telemetry Verification', () {
test('1. AppTelemetryService tracks Crashlytics metrics & custom performance traces', () {
AppTelemetryService.recordSessionStart(startupMs: 380, newUser: true);
final doubled = AppTelemetryService.traceSync('currency_convert', () => 42 * 2);
expect(doubled, 84);
expect(AppTelemetryService.crashFreeUsersPercent, greaterThan(0));
expect(AppTelemetryService.crashFreeSessionsPercent, greaterThan(0));
expect(AppTelemetryService.traces.containsKey('currency_convert'), isTrue);
expect(AppTelemetryService.traces['currency_convert']!.count, greaterThanOrEqualTo(2));
});
test('2. EnterpriseP2Engine enforces Admin security policies & Boss document approvals', () {
EnterpriseP2Engine.updateGlobalSecurityPolicy(
mfaRequired: true,
timeoutMinutes: 15,
trustedDeviceOnly: true,
);
expect(EnterpriseP2Engine.enforceGlobalMfa, isTrue);
expect(EnterpriseP2Engine.sessionTimeoutMinutes, 15);
final docs = EnterpriseP2Engine.documentsForBusiness('biz_test_p2');
expect(docs.isNotEmpty, isTrue);
final pending = docs.firstWhere((d) => d.status == 'PENDING_APPROVAL');
final approved = EnterpriseP2Engine.approveAndSignDocument(
docId: pending.docId,
signerName: 'Jane Director',
);
expect(approved.status, 'APPROVED');
expect(approved.signedBy, 'Jane Director');
expect(approved.version, pending.version + 1);
});
testWidgets('3. AdminAuditAndHealthCenter renders Crashlytics, Security Policies & Audit Logs strictly on Admin side', (tester) async {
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
testWidgets('4. BossEnterpriseBiAndDocsCard renders BI Forecasting & Document Approvals without Admin Crashlytics', (tester) async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
await tester.pumpWidget(
MaterialApp(
home: Scaffold(
body: SingleChildScrollView(
child: BossEnterpriseBiAndDocsCard(
store: store,
businessId: 'biz_boss_p2',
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
expect(find.textContaining('ADMIN CRASHLYTICS'), findsNothing);
});
});
}




