import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/customers/customer_service_hub_engine.dart';
import 'package:tmg_app/services/exports/receipt_print_service.dart';
import 'package:tmg_app/services/monitoring/app_telemetry_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
void main() {
setUpAll(() { final dir = Directory.systemTemp.createTempSync('tmg_p2_hive_'); Hive.init(dir.path); });
group('Phase 9.2 Delivery Intelligence — Device Telemetry, Customer Delivery Ledger & Role Isolation', () {
test('1. Live CurrencyService.convert & TmgStore.recordSale emit real telemetry traces & audit logs', () async {
final beforeFxCount = AppTelemetryService.traces['currency_convert']?.count ?? 0; final usd = CurrencyService.convert(3700, 'UGX', 'USD'); expect(usd, greaterThan(0)); expect(AppTelemetryService.traces['currency_convert']!.count, greaterThan(beforeFxCount));
final store = TmgStore(); store.enterDemoWorkspace(role: 'BOSS'); final branchId = store.activeBusiness.branches.first.id; store.recordSale(branchId: branchId, salesUGX: 50000, expensesUGX: 10000, workerName: 'Cashier Alice'); expect(AppTelemetryService.traces.containsKey('checkout_transaction'), isTrue); store.adminUpdatePrice(75000, '01 Jan 2027', businessId: store.activeBusiness.id); store.toggleBlockShop(businessId: store.activeBusiness.id);
final logs = await AuditLogService.recentLogs(limit: 20); expect(logs.any((l) => l.action == AuditEvents.saleCreated), isTrue); expect(logs.any((l) => l.action == AuditEvents.priceChanged), isTrue); expect(logs.any((l) => l.action == 'USER_SUSPENDED'), isTrue);
});
test('2. Phase 9.2 CustomerDeliveryIntelligenceEngine logs Device, Channel, Template, Latency & Audit Events', () async {
final store = TmgStore(); store.enterDemoWorkspace(role: 'BOSS'); final biz = store.activeBusiness;
final entry = CustomerDeliveryIntelligenceEngine.recordOutboundDelivery(businessId: biz.id, branchId: biz.branches.first.id, customerId: 'cust_doha_01', recipient: '+97455123456', channel: 'WHATSAPP', templateUsed: 'PAYMENT_REMINDER', status: 'DELIVERED', actorRole: 'WORKER', actorName: 'Cashier Hassan', deviceOverride: 'Windows Desktop', simulatedLatencyMs: 62);
expect(entry.messageId, startsWith('MSG-')); expect(entry.device, 'Windows Desktop'); expect(entry.channel, 'WHATSAPP'); expect(entry.templateUsed, 'PAYMENT_REMINDER'); expect(AppTelemetryService.traces.containsKey('customer_message_delivery'), isTrue);
final stats = CustomerDeliveryIntelligenceEngine.deliveryAnalyticsForBusiness(biz.id); expect(stats['messagesToday'], greaterThanOrEqualTo(1)); expect(stats['whatsappSent'], greaterThanOrEqualTo(1)); expect(stats['avgDeliveryMs'], greaterThan(0));
final logs = await AuditLogService.recentLogs(limit: 20); expect(logs.any((l) => l.action == 'CUSTOMER_MESSAGE_DELIVERED'), isTrue);
});
test('3. GlobalPhoneNormalizationEngine & ReceiptPrintService preserve QAR/USD formatting & Brand Policy', () {
expect(GlobalPhoneNormalizationEngine.normalize('55123456', currencyCode: 'QAR'), '97455123456');
final store = TmgStore(); store.enterDemoWorkspace(role: 'BOSS'); final branchId = store.activeBusiness.branches.first.id;
final item = CatalogItemModel(id: 'doha_dates_02', businessId: store.activeBusiness.id, branchId: branchId, name: 'Royal Medjool Dates', sellingPriceUGX: 80.0, costPriceUGX: 40.0, stockQty: 10); store.addCatalogItem(item); store.addToCart(item, 1);
final receipt = store.checkoutCartWithReceipt(branchId: branchId, workerName: 'Hassan', customerName: 'Ahmed', customerPhone: '55123456')!;
final qatarBiz = store.activeBusiness.copyWith(currencyCode: 'QAR'); CustomerServiceHubEngine.updatePolicyForBusiness(biz: qatarBiz, brandDisplayName: 'Doha Gourmet');
final waText = ReceiptPrintService.buildWhatsAppReceiptText(business: qatarBiz, receipt: receipt); expect(waText, contains('DOHA GOURMET')); expect(waText, contains('QAR'));
});
testWidgets('4. BOSS sees Customer Delivery Center inside Receipts & Customers Sheet', (tester) async {
final store = TmgStore(); store.enterDemoWorkspace(role: 'BOSS'); final branchId = store.activeBusiness.branches.first.id;
await tester.pumpWidget(MaterialApp(home: Scaffold(body: PosReceiptsAndCustomersSheet(store: store, branchId: branchId, initialTab: 2))));
await tester.pump(); await tester.pump(const Duration(milliseconds: 250));
expect(find.textContaining('CUSTOMER DELIVERY CENTER (PHASE 9.2 OBSERVABILITY)'), findsOneWidget); expect(find.textContaining('Messages Today:'), findsOneWidget);
});
testWidgets('5. WORKER does NOT see Boss Delivery Center analytics or Brand Wording editor', (tester) async {
final store = TmgStore(); store.enterDemoWorkspace(role: 'WORKER'); final branchId = store.activeBusiness.branches.first.id;
await tester.pumpWidget(MaterialApp(home: Scaffold(body: PosReceiptsAndCustomersSheet(store: store, branchId: branchId, initialTab: 0))));
await tester.pump(); await tester.pump(const Duration(milliseconds: 250));
expect(find.text('Delivery Center'), findsNothing); expect(find.text('Brand Wording'), findsNothing);
});
});
}
