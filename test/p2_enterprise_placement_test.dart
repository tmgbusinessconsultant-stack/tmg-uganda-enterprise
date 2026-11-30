import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/customers/customer_service_hub_engine.dart';
import 'package:tmg_app/services/exports/receipt_print_service.dart';
import 'package:tmg_app/services/monitoring/app_telemetry_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
import 'package:tmg_app/widgets/admin_audit_health_center.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_p2_hive_');
    Hive.init(dir.path);
  });

  group('Phase 9.0 & 9.1 — Customer Experience Intelligence, Global Phone Engine, Brand Policy & Multi-Currency Receipts', () {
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

    test('2. GlobalPhoneNormalizationEngine supports Qatar (+974), Uganda (+256), Kenya (+254), India (+91) & valid wa.me links', () {
      expect(GlobalPhoneNormalizationEngine.normalize('55123456', currencyCode: 'QAR'), '97455123456');
      expect(GlobalPhoneNormalizationEngine.normalize('+974 3311 2244', currencyCode: 'QAR'), '97433112244');
      expect(GlobalPhoneNormalizationEngine.normalize('0772123456', currencyCode: 'UGX'), '256772123456');
      expect(GlobalPhoneNormalizationEngine.normalize('0712345678', currencyCode: 'KES'), '254712345678');
      expect(GlobalPhoneNormalizationEngine.normalize('9876543210', currencyCode: 'INR'), '919876543210');

      final uri = GlobalPhoneNormalizationEngine.buildWhatsAppUri('55123456', 'As-salamu alaykum Ahmed', currencyCode: 'QAR');
      expect(uri.toString(), startsWith('https://wa.me'));
    });

    test('3. CustomerInteractionPolicy & ReceiptPrintService render QAR currency & Brand Display Name instead of Owner Name', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final branchId = store.activeBusiness.branches.first.id;

      final item = CatalogItemModel(
        id: 'doha_dates_01',
        businessId: store.activeBusiness.id,
        branchId: branchId,
        name: 'Organic Dates Box',
        sellingPriceUGX: 60.0,
        costPriceUGX: 35.0,
        stockQty: 20,
      );
      store.addCatalogItem(item);
      store.addToCart(item, 2);
      final receipt = store.checkoutCartWithReceipt(
        branchId: branchId,
        workerName: 'Hassan',
        customerName: 'Ahmed',
        customerPhone: '55123456',
      );
      expect(receipt, isNotNull);

      final qatarBiz = store.activeBusiness.copyWith(currencyCode: 'QAR');
      final updatedPolicy = CustomerServiceHubEngine.updatePolicyForBusiness(
        biz: qatarBiz,
        brandDisplayName: 'Doha Fresh Market',
        greetingTemplate: 'As-salamu alaykum {customer}, welcome to {brand}!',
        receiptFooter: 'Shukran for shopping at Doha Fresh Market!',
      );
      expect(updatedPolicy.brandDisplayName, 'Doha Fresh Market');

      final waText = ReceiptPrintService.buildWhatsAppReceiptText(business: qatarBiz, receipt: receipt!);
      expect(waText, contains('DOHA FRESH MARKET'));
      expect(waText, contains('QAR'));
      expect(waText, contains('Shukran for shopping at Doha Fresh Market!'));
    });

    test('4. Phase 9.0 Voice of Customer clustering & Feature Health Score flag features below 60', () {
      CustomerServiceHubEngine.recordVoiceOfCustomer(
        businessId: 'biz_doha_01',
        source: 'WhatsApp',
        role: 'BOSS',
        country: 'Qatar',
        industry: 'Retail',
        feature: 'Multi-Currency Receipts',
        topicKey: 'currency_receipt_formatting',
        summary: 'Confirming QAR symbol on 80mm thermal receipt',
        severity: 'HIGH',
      );
      final clusters = CustomerServiceHubEngine.clusterCustomerFeedback();
      expect(clusters.any((c) => c.topicKey == 'currency_receipt_formatting' && c.reportCount >= 2), isTrue);

      final scores = CustomerServiceHubEngine.computeFeatureHealthScores();
      expect(scores.any((s) => s.needsReview && s.score < 60), isTrue);
    });

    testWidgets('5. TMG_ADMIN sees Phase 9.0 Voice of Customer & Feature Health Intelligence on Admin Dashboard', (tester) async {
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

      expect(find.textContaining('PHASE 9.0: VOICE OF CUSTOMER & FEATURE HEALTH INTELLIGENCE'), findsOneWidget);
    });
  });
}

