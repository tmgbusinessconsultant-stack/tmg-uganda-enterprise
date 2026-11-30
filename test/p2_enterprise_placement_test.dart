import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/features/enterprise/developer_portal_screen.dart';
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
group('Phase 8.6 Developer Success Intelligence & CI/CD — Feature Adoption, Heatmap, Engagement & Role Isolation', () {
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
test('2. Phase 8.6 Developer Success Intelligence computes Feature Adoption, Usage Heatmap, Engagement Score & API Volume', () {
final success = EnterpriseP2Engine.developerSuccessIntelligence('dev_kampala_fintech');
final features = success['featureAdoption'] as List<Map<String, dynamic>>;
final heatmap = success['usageHeatmap'] as List<Map<String, dynamic>>;
final apiIntel = success['apiAndWebhookIntelligence'] as Map<String, dynamic>;
expect(features.length, 4);
expect(heatmap.length, 3);
expect(success['customerEngagementScore'], inInclusiveRange(60, 99));
expect(apiIntel['dailyApiCalls'], greaterThan(0));
expect(File('.github/workflows/ci_release.yml').existsSync(), isTrue);
});
testWidgets('3. TMG_ADMIN sees Marketplace Financial Operations & Governance strictly on Admin side', (tester) async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'TMG_ADMIN');
await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AdminAuditAndHealthCenter(store: store)))));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('MARKETPLACE FINANCIAL OPERATIONS & PAYOUT SCHEDULER'), findsOneWidget);
expect(find.textContaining('Customer Engagement Score:'), findsNothing);
});
testWidgets('4. BOSS sees TMG App Store Catalog & Billing ONLY (NO Developer Feature Adoption or Heatmap)', (tester) async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: BossEnterpriseBiAndDocsCard(store: store, businessId: store.activeBusiness.id, businessName: 'TMG Logistics', totalSales: 12000000, totalExpenses: 4000000, recordCount: 10, workerCount: 4)))));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('App Store'), findsOneWidget);
await tester.tap(find.text('App Store'));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('App Store Catalog'), findsOneWidget);
expect(find.textContaining('Customer Engagement Score:'), findsNothing);
});
testWidgets('5. TMG_DEVELOPER sees Customer Engagement Score, Feature Adoption, Usage Heatmap & Support Analytics', (tester) async {
final store = TmgStore();
await tester.pumpWidget(MaterialApp(home: DeveloperPortalScreen(store: store)));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('Analytics & Trust KYC'), findsOneWidget);
await tester.tap(find.text('Analytics & Trust KYC'));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('Customer Engagement Score:'), findsOneWidget);
expect(find.textContaining('Feature Adoption:'), findsOneWidget);
expect(find.textContaining('Usage Heatmap:'), findsOneWidget);
});
});
}
