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
group('Phase 4-6 Enterprise Platform — Automation, Notifications, Search, Data Warehouse & Portals', () {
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
test('2. Phase 6 Workflow Automation, Notifications, Global SearchIndex & Multi-Year Data Warehouse work end-to-end', () async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
final biz = store.activeBusiness;
final smallRule = EnterpriseP2Engine.evaluateApprovalRule(
businessId: biz.id,
amount: 450,
currencyCode: 'USD',
itemLabel: 'Office Stationery',
);
expect(smallRule.autoApproved, isTrue);
expect(smallRule.ruleName, 'AUTO_APPROVE_UNDER_1K');
final largeRule = EnterpriseP2Engine.evaluateApprovalRule(
businessId: biz.id,
amount: 65000,
currencyCode: 'USD',
itemLabel: 'Regional Fleet Acquisition',
);
expect(largeRule.autoApproved, isFalse);
expect(largeRule.assignedApprover, contains('CEO'));
final ntf = EnterpriseP2Engine.dispatchNotification(
businessId: biz.id,
channel: 'WhatsApp',
eventType: 'Workflow Escalated',
recipient: biz.bossName,
message: 'CEO sign-off required for \$65,000 fleet order',
);
expect(ntf.channel, 'WhatsApp');
final hits = await EnterpriseP2Engine.searchEnterpriseIndex(
business: biz,
allRecords: store.allRecords,
query: '',
);
expect(hits.isNotEmpty, isTrue);
final warehouse = EnterpriseP2Engine.buildMultiYearWarehouse(
business: biz,
allRecords: store.allRecords,
reportingCurrency: 'USD',
);
expect(warehouse.length, 4);
expect(warehouse.first.year, 2024);
expect(warehouse.last.year, 2027);
expect(warehouse.last.isProjection, isTrue);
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
testWidgets('4. BossEnterpriseBiAndDocsCard opens Phase 6 Global Search, Workflow Rules, Notifications & Data Warehouse', (tester) async {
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
expect(find.text('Global Search'), findsOneWidget);
expect(find.text('Workflow Rules'), findsOneWidget);
expect(find.text('Notifications'), findsOneWidget);
expect(find.text('Data Warehouse'), findsOneWidget);
expect(find.textContaining('ADMIN CRASHLYTICS'), findsNothing);
});
});
}
