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
group('Phase 8.3 Marketplace Financial Operations — Statements, Payout Scheduler, Tax & Refund Ledger', () {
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
test('2. Phase 8.3 Payout Scheduler, Monthly Developer Statements, Tax Withholding & Refund Ledger work end-to-end', () async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
final biz = store.activeBusiness;
final dev = EnterpriseP2Engine.registerDeveloper(
companyName: 'Kigali FinTech Cloud',
taxId: 'RW-TIN-30091',
country: 'Rwanda',
payoutAccount: 'Bank of Kigali ••••1104',
);
final app = EnterpriseP2Engine.submitAppForReview(
developerId: dev.developerId,
developerName: dev.companyName,
name: 'RRA EBM v2 Tax Sync',
description: 'Automated Rwanda Revenue Authority EBM fiscal receipt integration',
category: 'Tax',
monthlyPriceUsd: 50.0,
requestedPermissions: const ['read:invoices', 'webhooks:manage'],
);
EnterpriseP2Engine.reviewMarketplaceApp(appId: app.appId, approve: true);
EnterpriseP2Engine.installMarketplaceApp(
businessId: biz.id,
appId: app.appId,
actorName: biz.bossName,
);
final preStmt = EnterpriseP2Engine.developerFinancialStatement(dev.developerId);
expect(preStmt['grossRevenueUsd'], 50.0);
expect(preStmt['tmgCommissionUsd'], 10.0);
expect(preStmt['pendingGrossUsd'], 40.0);
expect(preStmt['pendingTaxUsd'], 4.0);
expect(preStmt['pendingNetUsd'], 36.0);
EnterpriseP2Engine.updatePayoutSchedule(cadence: 'Weekly');
expect(EnterpriseP2Engine.payoutScheduleCadence, 'Weekly');
final batch = EnterpriseP2Engine.runScheduledDeveloperPayouts();
expect(batch.any((p) => p['developerId'] == dev.developerId && p['netPaidUsd'] == 36.0), isTrue);
final finSummary = EnterpriseP2Engine.marketplaceFinancialSummary();
expect(finSummary['tmgRevenueUsd'], greaterThanOrEqualTo(10.0));
expect(finSummary['taxWithheldUsd'], greaterThanOrEqualTo(4.0));
final logs = await AuditLogService.recentLogs(limit: 20);
expect(logs.any((l) => l.action == 'MARKETPLACE_PAYOUT_SCHEDULE_UPDATED'), isTrue);
expect(logs.any((l) => l.action == 'MARKETPLACE_BATCH_PAYOUT_EXECUTED'), isTrue);
});
testWidgets('3. TMG_ADMIN sees Marketplace Financial Operations, Payout Batch & Tax Withheld', (tester) async {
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
expect(find.textContaining('MARKETPLACE FINANCIAL OPERATIONS & PAYOUT SCHEDULER'), findsOneWidget);
expect(find.text('Run Payout Batch'), findsOneWidget);
});
testWidgets('4. BOSS sees TMG App Store Catalog & Billing ONLY (NO Payout Scheduler or Platform Tax Ledger)', (tester) async {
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
expect(find.text('App Store'), findsOneWidget);
await tester.tap(find.text('App Store'));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('App Store Catalog'), findsOneWidget);
expect(find.text('Run Payout Batch'), findsNothing);
expect(find.textContaining('MARKETPLACE FINANCIAL OPERATIONS'), findsNothing);
});
testWidgets('5. TMG_DEVELOPER sees Monthly Developer Statement, Gross/Net Revenue & Tax Withheld', (tester) async {
final store = TmgStore();
await tester.pumpWidget(
MaterialApp(
home: DeveloperPortalScreen(store: store),
),
);
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('Payouts, Tax & Sandbox'), findsOneWidget);
await tester.tap(find.text('Payouts, Tax & Sandbox'));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('MONTHLY DEVELOPER STATEMENT'), findsOneWidget);
expect(find.text('Run Payout Batch'), findsNothing);
});
});
}
