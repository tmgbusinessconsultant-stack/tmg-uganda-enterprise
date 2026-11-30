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
group('Phase 4-7 Enterprise Platform — Automation, Search, Data Warehouse, Portals & Integrations', () {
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
test('2. Phase 7 API Keys, Signed Webhooks & ERP/Accounting/CRM Connectors work end-to-end', () async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
final biz = store.activeBusiness;
final apiKey = EnterpriseP2Engine.issueApiKey(
businessId: biz.id,
label: 'NetSuite Production Connector',
actorName: biz.bossName,
);
expect(apiKey.active, isTrue);
expect(apiKey.maskedKey, startsWith('tmg_live_'));
final webhooks = EnterpriseP2Engine.webhooksForBusiness(biz.id);
expect(webhooks.isNotEmpty, isTrue);
final delivered = EnterpriseP2Engine.dispatchWebhookEvent(
businessId: biz.id,
eventName: 'invoice.created',
payloadSummary: 'INV-2026-0881',
);
expect(delivered, greaterThanOrEqualTo(1));
final connectors = EnterpriseP2Engine.connectorsForBusiness(biz.id);
final netsuite = connectors.firstWhere((c) => c.providerName == 'Oracle NetSuite');
expect(netsuite.connected, isFalse);
final synced = EnterpriseP2Engine.toggleAndSyncConnector(
connectorId: netsuite.connectorId,
actorName: biz.bossName,
);
expect(synced.connected, isTrue);
expect(synced.syncedRecordsCount, 25);
final logs = await AuditLogService.recentLogs(limit: 15);
expect(logs.any((l) => l.action == 'API_KEY_ISSUED'), isTrue);
expect(logs.any((l) => l.action == 'WEBHOOK_EVENT_DISPATCHED'), isTrue);
expect(logs.any((l) => l.action == 'ERP_CONNECTOR_SYNCED'), isTrue);
});
testWidgets('3. AdminAuditAndHealthCenter renders Crashlytics, Live Traces & Security Policies strictly on Admin side', (tester) async {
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
});
testWidgets('4. BossEnterpriseBiAndDocsCard opens Phase 7 Integrations & API console without Admin Crashlytics', (tester) async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
await tester.pumpWidget(
MaterialApp(
home: Scaffold(
body: SingleChildScrollView(
child: BossEnterpriseBiAndDocsCard(
store: store,
businessId: store.activeBusiness.id,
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
expect(find.text('Search & Rules'), findsOneWidget);
await tester.tap(find.text('Search & Rules'));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('Integrations & API'), findsOneWidget);
await tester.tap(find.text('Integrations & API'));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('Generate API Key'), findsOneWidget);
expect(find.textContaining('SAP S/4HANA'), findsOneWidget);
expect(find.textContaining('ADMIN CRASHLYTICS'), findsNothing);
});
});
}
