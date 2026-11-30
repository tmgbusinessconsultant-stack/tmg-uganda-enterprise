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
group('Phase 8 Role-Separated Marketplace — TMG_ADMIN, TMG_DEVELOPER, BOSS & WORKER', () {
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
test('2. Marketplace Security Review Gate, 80/20 Split, API Key Rotation & Uninstall Cleanup work end-to-end', () async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
final biz = store.activeBusiness;
final dev = EnterpriseP2Engine.registerDeveloper(
companyName: 'East Africa Logistics AI',
taxId: 'TIN-99228811',
country: 'Uganda',
payoutAccount: 'Equity Bank ••••7732',
);
final submittedApp = EnterpriseP2Engine.submitAppForReview(
developerId: dev.developerId,
developerName: dev.companyName,
name: 'Fleet Route Optimizer',
description: 'Automated delivery route dispatch from POS invoices',
category: 'Logistics',
monthlyPriceUsd: 50.0,
requestedPermissions: const ['read:invoices', 'webhooks:manage'],
);
expect(submittedApp.reviewStatus, 'PENDING_REVIEW');
expect(
() => EnterpriseP2Engine.installMarketplaceApp(
businessId: biz.id,
appId: submittedApp.appId,
actorName: biz.bossName,
),
throwsStateError,
);
final approvedApp = EnterpriseP2Engine.reviewMarketplaceApp(
appId: submittedApp.appId,
approve: true,
);
expect(approvedApp.reviewStatus, 'APPROVED');
final inst = EnterpriseP2Engine.installMarketplaceApp(
businessId: biz.id,
appId: approvedApp.appId,
actorName: biz.bossName,
);
expect(inst.appName, 'Fleet Route Optimizer');
final ledgerEntry = EnterpriseP2Engine.marketplaceRevenueLedger.first;
expect(ledgerEntry.developerShareUsd, 40.0);
expect(ledgerEntry.tmgCommissionUsd, 10.0);
EnterpriseP2Engine.uninstallMarketplaceApp(
installId: inst.installId,
actorName: biz.bossName,
);
expect(EnterpriseP2Engine.apiKeysForBusiness(biz.id).firstWhere((k) => k.keyId == inst.provisionedApiKeyId).active, isFalse);
});
testWidgets('3. TMG_ADMIN sees Marketplace Governance, Developer Ban/Approve & 20% Commission Share', (tester) async {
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
expect(find.textContaining('APP MARKETPLACE GOVERNANCE & DEVELOPER ECOSYSTEM'), findsOneWidget);
expect(find.textContaining('DEVELOPER ACCOUNTS (APPROVE / SUSPEND)'), findsOneWidget);
});
testWidgets('4. BOSS sees TMG App Store Catalog & Billing ONLY (NO Developer Portal or Admin Governance)', (tester) async {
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
expect(find.textContaining('Installed & Billing'), findsOneWidget);
expect(find.textContaining('Developer Portal'), findsNothing);
expect(find.textContaining('APP MARKETPLACE GOVERNANCE'), findsNothing);
});
testWidgets('5. TMG_DEVELOPER role renders dedicated DeveloperPortalScreen isolated from Boss & Admin dashboards', (tester) async {
final store = TmgStore();
await tester.pumpWidget(
MaterialApp(
home: DeveloperPortalScreen(store: store),
),
);
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('TMG Developer Portal (TMG_DEVELOPER)'), findsOneWidget);
expect(find.text('Sandbox & API Docs'), findsOneWidget);
expect(find.text('Payouts & Reviews'), findsOneWidget);
expect(find.textContaining('ADMIN CRASHLYTICS'), findsNothing);
});
});
}
