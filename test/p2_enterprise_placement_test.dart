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
group('Phase 4 & Phase 5 Enterprise Expansion — BI, Collaboration, Client/Supplier Portals & Board Packs', () {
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
test('2. Phase 5 Client Portal Sign-Off, Supplier PO Verification & Executive Pack Generator work end-to-end', () async {
final store = TmgStore();
store.enterDemoWorkspace(role: 'BOSS');
final bizId = store.activeBusiness.id;
final docs = EnterpriseP2Engine.documentsForBusiness(bizId);
final signed = EnterpriseP2Engine.recordExternalClientSignOff(
docId: docs.first.docId,
clientName: 'Qatar Hospitality Group',
paymentReference: 'QAR-WIRE-99412',
);
expect(signed.clientSignedBy, 'Qatar Hospitality Group');
expect(signed.clientPaymentRef, 'QAR-WIRE-99412');
final pos = EnterpriseP2Engine.supplierOrdersForBusiness(bizId, currencyCode: 'QAR');
expect(pos.isNotEmpty, isTrue);
final verifiedPo = EnterpriseP2Engine.confirmSupplierDelivery(
poId: pos.first.poId,
supplierName: pos.first.supplierName,
);
expect(verifiedPo.status, 'VERIFIED');
final pack = EnterpriseP2Engine.generateExecutivePack(
business: store.activeBusiness,
allRecords: store.allRecords,
packType: 'PDF Board Report',
scheduleCadence: 'Monthly',
reportingCurrency: 'USD',
peerBusinesses: store.businesses,
);
expect(pack.packType, 'PDF Board Report');
expect(pack.scheduleCadence, 'Monthly');
expect(pack.generatedSummary, contains('PDF Board Report'));
final logs = await AuditLogService.recentLogs(limit: 15);
expect(logs.any((l) => l.action == 'EXTERNAL_CLIENT_SIGNED'), isTrue);
expect(logs.any((l) => l.action == 'SUPPLIER_DELIVERY_VERIFIED'), isTrue);
expect(logs.any((l) => l.action == 'EXECUTIVE_PACK_GENERATED'), isTrue);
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
testWidgets('4. BossEnterpriseBiAndDocsCard opens External Stakeholder Portals & Executive Pack Generator', (tester) async {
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
expect(find.text('Portals & Board Packs'), findsOneWidget);
await tester.tap(find.text('Portals & Board Packs'));
await tester.pump();
await tester.pump(const Duration(milliseconds: 250));
expect(find.text('Client Portal'), findsOneWidget);
expect(find.text('Supplier Portal'), findsOneWidget);
expect(find.text('Executive Packs'), findsOneWidget);
expect(find.textContaining('ADMIN CRASHLYTICS'), findsNothing);
});
});
}
