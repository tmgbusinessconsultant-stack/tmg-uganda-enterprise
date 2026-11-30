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
group('Phase 8.1 Marketplace Trust Layer — 4-Pillar KYC, Changelogs, Analytics & Payout/Tax Settlement', () {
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
test('2. Phase 8.1 4-Pillar Developer KYC, App Changelogs, Retention Analytics & Payout/Tax Settlement work end-to-end', () async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
final biz = store.activeBusiness;
final dev = EnterpriseP2Engine.registerDeveloper(
companyName: 'Doha Cloud FinTech',
taxId: 'QA-TAX-55019',
country: 'Qatar',
payoutAccount: 'QNB IBAN ••••3310',
);
expect(EnterpriseP2Engine.isDeveloperFullyVerified(dev.developerId), isFalse);
EnterpriseP2Engine.updateDeveloperKycCheck(developerId: dev.developerId, pillar: 'identityVerified', verified: true);
EnterpriseP2Engine.updateDeveloperKycCheck(developerId: dev.developerId, pillar: 'businessVerified', verified: true);
EnterpriseP2Engine.updateDeveloperKycCheck(developerId: dev.developerId, pillar: 'taxVerified', verified: true);
EnterpriseP2Engine.updateDeveloperKycCheck(developerId: dev.developerId, pillar: 'bankVerified', verified: true);
expect(EnterpriseP2Engine.isDeveloperFullyVerified(dev.developerId), isTrue);
final submittedApp = EnterpriseP2Engine.submitAppForReview(
developerId: dev.developerId,
developerName: dev.companyName,
name: 'QAR Multi-Branch Tax Suite',
description: 'Automated GCC VAT & QAR ledger export',
category: 'Tax',
monthlyPriceUsd: 100.0,
requestedPermissions: const ['read:invoices', 'webhooks:manage'],
);
final approvedApp = EnterpriseP2Engine.reviewMarketplaceApp(appId: submittedApp.appId, approve: true);
EnterpriseP2Engine.publishAppVersion(
appId: approvedApp.appId,
versionNotes: 'v1.1.0: Added automated GCC audit trail export',
developerName: dev.companyName,
);
expect(EnterpriseP2Engine.changelogForApp(approvedApp.appId).first, contains('v1.1.0'));
EnterpriseP2Engine.installMarketplaceApp(
businessId: biz.id,
appId: approvedApp.appId,
actorName: biz.bossName,
);
final analytics = EnterpriseP2Engine.developerAnalyticsSnapshot(dev.developerId);
expect(analytics['installs'], 1);
expect(analytics['retentionPercent'], 100.0);
final payout = EnterpriseP2Engine.settleDeveloperPayout(developerId: dev.developerId);
expect(payout['grossUsd'], 80.0);
expect(payout['taxWithheldUsd'], 8.0);
expect(payout['netPaidUsd'], 72.0);
final logs = await AuditLogService.recentLogs(limit: 20);
expect(logs.any((l) => l.action == 'DEVELOPER_KYC_UPDATED'), isTrue);
expect(logs.any((l) => l.action == 'APP_VERSION_PUBLISHED'), isTrue);
expect(logs.any((l) => l.action == 'DEVELOPER_PAYOUT_COMPLETED'), isTrue);
});
testWidgets('3. TMG_ADMIN sees Marketplace Governance, Developer Ban/Approve & Payout Controls', (tester) async {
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
testWidgets('5. TMG_DEVELOPER role renders 4/4 KYC Verified badge, Analytics & Tax Payouts', (tester) async {
final store = TmgStore();
await tester.pumpWidget(
MaterialApp(
home: DeveloperPortalScreen(store: store),
),
);
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('TMG Developer Portal (TMG_DEVELOPER)'), findsOneWidget);
expect(find.text('4/4 KYC VERIFIED'), findsOneWidget);
expect(find.text('Analytics & Trust KYC'), findsOneWidget);
expect(find.text('Payouts, Tax & Sandbox'), findsOneWidget);
});
});
}
