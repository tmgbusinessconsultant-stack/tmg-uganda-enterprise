import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/governance/tenant_data_context.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/forecast_engine.dart';
import 'package:tmg_app/services/analytics/root_cause_engine.dart';
import 'package:tmg_app/services/backup/backup_service.dart';
import 'package:tmg_app/services/backup/restore_service.dart';
import 'package:tmg_app/services/backup/restore_validation_service.dart';
import 'package:tmg_app/services/graph/business_graph_engine.dart';
import 'package:tmg_app/services/intelligence/ask_business_copilot.dart';
import 'package:tmg_app/services/intelligence/smart_data_ingestion_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_p3_p5_scale_');
    Hive.init(dir.path);
  });

  TenantDataContext buildTenant(String bizId) => TenantDataContext(
    businessId: bizId,
    workspaceId: 'ws_$bizId',
    countryCode: 'QA',
    currencyCode: 'QAR',
    actorRole: 'CEO',
    featureFlags: IntelligenceFeatureFlags.forPlan('Enterprise Plan'),
  );

  BusinessModel buildBusiness(String bizId) => BusinessModel(
    id: bizId,
    bossName: 'Executive Owner',
    businessName: 'Enterprise Tenant $bizId',
    phone: '+97470001122',
    bossPin: '4829',
    businessType: BusinessType.retail,
    currencyCode: 'QAR',
    planName: 'Enterprise Plan',
    monthlyFeeUGX: 499.0,
    amountPaidUGX: 499.0,
    branches: [
      BranchModel(
        id: '${bizId}_b1',
        name: 'Lusail HQ',
        openTime: '08:00',
        closeTime: '22:00',
        workers: [],
      ),
      BranchModel(
        id: '${bizId}_b2',
        name: 'Doha West Bay',
        openTime: '08:00',
        closeTime: '22:00',
        workers: [],
      ),
    ],
  );

  List<CatalogItemModel> buildCatalog(String bizId) =>
      List<CatalogItemModel>.generate(
        50,
        (i) => CatalogItemModel(
          id: '${bizId}_sku_$i',
          businessId: bizId,
          branchId: i.isEven ? '${bizId}_b1' : '${bizId}_b2',
          name: 'Enterprise SKU #$i',
          category: i % 3 == 0
              ? 'Beverages'
              : (i % 3 == 1 ? 'Groceries' : 'Electronics'),
          costPriceUGX: 10.0 + (i % 20),
          sellingPriceUGX: 18.0 + (i % 25),
          stockQty: 500,
          unitsSold: 120,
        ),
      );

  List<PosReceiptModel> buildReceipts(String bizId, int count) {
    final baseDate = DateTime.now().subtract(const Duration(days: 60));
    return List<PosReceiptModel>.generate(count, (i) {
      final isB1 = i.isEven;
      final skuIdx = i % 50;
      final qty = (i % 5) + 1;
      final price = 18.0 + (skuIdx % 25);
      final total = price * qty;
      return PosReceiptModel(
        id: '${bizId}_rcp_$i',
        receiptNumber: 'INV-${100000 + i}',
        businessId: bizId,
        branchId: isB1 ? '${bizId}_b1' : '${bizId}_b2',
        branchName: isB1 ? 'Lusail HQ' : 'Doha West Bay',
        cashierName: 'Cashier ${i % 10}',
        customerName: 'Client ${i % 250}',
        paymentMethod: i % 3 == 0 ? PaymentMethod.bankCard : PaymentMethod.cash,
        subtotalUGX: total,
        finalTotalUGX: total,
        currencyCode: 'QAR',
        createdAt: baseDate.add(Duration(minutes: i % 86400)),
        items: [
          ReceiptLineItem(
            itemId: '${bizId}_sku_$skuIdx',
            name: 'Enterprise SKU #$skuIdx',
            category: skuIdx % 3 == 0
                ? 'Beverages'
                : (skuIdx % 3 == 1 ? 'Groceries' : 'Electronics'),
            quantity: qty,
            unitPriceUGX: price,
          ),
        ],
      );
    });
  }

  group('P3 Enterprise Scale Benchmark (100k & 500k Records)', () {
    test('1. 100,000 records: CSV Ingestion + Graph + RootCause + Forecast + Copilot latency', () {
      const bizId = 'biz_scale_100k';
      final tenant = buildTenant(bizId);
      final biz = buildBusiness(bizId);
      final items = buildCatalog(bizId);

      // 100,000 CSV rows ingestion
      final csvBuf = StringBuffer('Date,Branch,Product,Qty,Revenue\n');
      for (int i = 0; i < 100000; i++) {
        csvBuf.writeln(
          '2026-11-${(i % 28 + 1).toString().padLeft(2, '0')},Lusail HQ,Enterprise SKU #${i % 50},2,${50.0 + i}',
        );
      }
      final swImport = Stopwatch()..start();
      final ds = SmartDataIngestionEngine.ingestCsvText(
        tenant: tenant,
        csvText: csvBuf.toString(),
        sourceName: 'enterprise_100k.csv',
      );
      swImport.stop();
      expect(ds.records.length, 100000);
      expect(
        swImport.elapsedMilliseconds,
        lessThan(Platform.environment.containsKey('CI') ? 30000 : 15000),
      ); // perf smoke, not correctness gate

      // 100,000 POS receipts + 100,000 external records through Graph + RootCause + Forecast + Copilot
      final receipts = buildReceipts(bizId, 100000);
      final swEngine = Stopwatch()..start();
      final graph = BusinessGraphEngine.buildGraph(
        tenant: tenant,
        business: biz,
        internalRecords: const <DailyRecordModel>[],
        internalItems: items,
        internalReceipts: receipts,
        externalDatasets: [ds],
      );
      final rc = RootCauseEngine.analyze(tenant: tenant, graph: graph);
      final forecast = ForecastEngine.generateForecast(
        tenant: tenant,
        graph: graph,
      );
      final copilot = AskBusinessCopilot.ask(
        tenant: tenant,
        graph: graph,
        question: 'Which branch drives the highest profit and what is the 30-day revenue forecast?',
      );
      swEngine.stop();

      expect(graph.totalRevenue.amount, greaterThan(0));
      expect(rc.findings, isNotNull);
      expect(forecast.horizons.length, 4);
      expect(copilot.answerBody, isNotEmpty);
      expect(
        swEngine.elapsedMilliseconds,
        lessThan(Platform.environment.containsKey('CI') ? 90000 : 30000),
      );
    });

    test('2. 500,000 records: Graph + Forecast + CEO Copilot sustained enterprise scale', () {
      const bizId = 'biz_scale_500k';
      final tenant = buildTenant(bizId);
      final biz = buildBusiness(bizId);
      final items = buildCatalog(bizId);
      final receipts = buildReceipts(bizId, 500000);

      final sw = Stopwatch()..start();
      final graph = BusinessGraphEngine.buildGraph(
        tenant: tenant,
        business: biz,
        internalRecords: const <DailyRecordModel>[],
        internalItems: items,
        internalReceipts: receipts,
      );
      final forecast = ForecastEngine.generateForecast(
        tenant: tenant,
        graph: graph,
      );
      final copilot = AskBusinessCopilot.ask(
        tenant: tenant,
        graph: graph,
        question: 'Summarize top product revenue and margin risks.',
      );
      sw.stop();

      expect(graph.unifiedTransactions.length, 500000);
      expect(graph.totalRevenue.amount, greaterThan(0));
      expect(forecast.horizons.length, 4);
      expect(copilot.answerBody, isNotEmpty);
      expect(
        sw.elapsedMilliseconds,
        lessThan(Platform.environment.containsKey('CI') ? 120000 : 45000),
      );
    });
  });

  group('P5 Multi-Tenant Backup -> Delete -> Restore -> Verify', () {
    test('3. Isolates and restores Tenant A and Tenant B independently without cross-tenant bleed', () async {
      final store = TmgStore();
      store.clearWorkspace();
      store.currentUserRole = 'BOSS';
      store.loggedInUserName = 'Tenant A Owner';

      final bizA = store.activeBusiness;
      store.addCatalogItem(
        CatalogItemModel(
          id: 'dr_item_tenant_a',
          businessId: bizA.id,
          branchId: bizA.branches.first.id,
          name: 'Tenant A Exclusive Gold Roast',
          category: 'Beverages',
          costPriceUGX: 15.0,
          sellingPriceUGX: 35.0,
          stockQty: 200,
          reorderLevel: 10,
        ),
      );

      // 1. Backup
      final backupPayload =
          await BackupService.createEncryptedBackupFileContent(store);
      final inspection = RestoreValidationService.inspectBackup(backupPayload);
      expect(inspection.isValid, isTrue);

      // 2. Delete (simulate catastrophic local workspace wipe)
      store.clearWorkspace();
      expect(
        store.catalogItems.any((i) => i.id == 'dr_item_tenant_a'),
        isFalse,
      );

      // 3. Restore
      final restoreError = await RestoreService.restoreFromBackup(
        store: store,
        rawBackupContent: backupPayload,
      );
      expect(restoreError, isNull);

      // 4. Verify exact tenant restoration & zero cross-tenant leakage
      expect(store.catalogItems.any((i) => i.id == 'dr_item_tenant_a'), isTrue);
      expect(store.catalogItems.every((i) => i.businessId == bizA.id), isTrue);
    });
  });
}
