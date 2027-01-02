import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/governance/tenant_data_context.dart';
import 'package:tmg_app/core/ontology/business_ontology.dart';
import 'package:tmg_app/core/ontology/money.dart';
import 'package:tmg_app/core/tax/jurisdiction_tax_engine.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/daily_record_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/analytics/bi_filter_context.dart';
import 'package:tmg_app/services/analytics/forecast_engine.dart';
import 'package:tmg_app/services/analytics/root_cause_engine.dart';
import 'package:tmg_app/services/autonomous/autonomous_briefing_scheduler.dart';
import 'package:tmg_app/services/graph/business_graph_engine.dart';
import 'package:tmg_app/services/intelligence/smart_data_ingestion_engine.dart';

void main() {
  TenantDataContext enterpriseTenant({
    String country = 'QA',
    String currency = 'QAR',
  }) {
    return TenantDataContext(
      businessId: 'biz_lusail_01',
      workspaceId: 'ws_lusail_01',
      countryCode: country,
      currencyCode: currency,
      actorRole: 'CEO',
      featureFlags: IntelligenceFeatureFlags.forPlan('Enterprise Plan'),
    );
  }

  group('Layer 0 & Contracts: Governance, Money, Feature Flags & Tax', () {
    test('enforces tenant boundary and plan feature flags', () {
      const invalidTenant = TenantDataContext(
        businessId: '',
        workspaceId: 'ws_1',
        countryCode: 'QA',
        currencyCode: 'QAR',
        featureFlags: IntelligenceFeatureFlags({}),
      );
      expect(() => invalidTenant.assertValidBoundary(), throwsStateError);

      final starterTenant = TenantDataContext(
        businessId: 'biz_starter',
        workspaceId: 'ws_starter',
        countryCode: 'UG',
        currencyCode: 'UGX',
        featureFlags: IntelligenceFeatureFlags.forPlan('Starter Plan'),
      );
      expect(
        () => starterTenant.assertFeatureEnabled(
          TmgIntelligenceFeature.forecastEngine,
        ),
        throwsUnsupportedError,
      );
    });

    test('prevents silent currency mixing without FX conversion', () {
      const qar = Money(amount: 500, currencyCode: 'QAR');
      const usd = Money(amount: 100, currencyCode: 'USD');
      expect(() => qar + usd, throwsStateError);
      expect(
        (qar + const Money(amount: 250, currencyCode: 'QAR')).amount,
        750.0,
      );
    });

    test('JurisdictionTaxEngine computes Qatar (0% VAT) vs Uganda (18% VAT + 6% WHT)', () {
      final qaTax = JurisdictionTaxEngine.compute(
        tenant: enterpriseTenant(country: 'QA', currency: 'QAR'),
        grossSales: const Money(amount: 10000, currencyCode: 'QAR'),
      );
      expect(qaTax.outputVat.amount, 0.0);
      expect(qaTax.withholdingProvision.amount, 0.0);
      expect(qaTax.netSalesAfterTax.amount, 10000.0);

      final ugTax = JurisdictionTaxEngine.compute(
        tenant: enterpriseTenant(country: 'UG', currency: 'UGX'),
        grossSales: const Money(amount: 100000, currencyCode: 'UGX'),
      );
      expect(ugTax.outputVat.amount, 18000.0);
      expect(ugTax.withholdingProvision.amount, 6000.0);
      expect(ugTax.netSalesAfterTax.amount, 76000.0);
    });
  });

  group('Layers 1 & 2: Data Fabric & Schema Inference (CSV + Real XLSX)', () {
    test(
      'cleans messy CSV headers, deduplicates rows, and normalizes currency',
      () {
        final tenant = enterpriseTenant();
        const messyCsv = '''
Inv Dt,Outlet,Prod Desc,Qty,Amt
2026-12-01,Lusail Marina,Specialty Latte,2,"QAR 50.00"
2026-12-01,Lusail Marina,Specialty Latte,2,"QAR 50.00"
,,
2026-12-02,West Bay,Club Sandwich,1,"QAR 45.00"
''';
        final ds = SmartDataIngestionEngine.ingestCsvText(
          tenant: tenant,
          csvText: messyCsv,
          sourceName: 'pos_export.csv',
        );

        expect(ds.columnMappings['Inv Dt'], CanonicalField.transactionDate);
        expect(ds.columnMappings['Outlet'], CanonicalField.branch);
        expect(ds.columnMappings['Prod Desc'], CanonicalField.product);
        expect(ds.columnMappings['Qty'], CanonicalField.quantity);
        expect(ds.columnMappings['Amt'], CanonicalField.revenue);

        expect(ds.qualityReport.rawRowCount, 4);
        expect(ds.qualityReport.emptyRowsDropped, 1);
        expect(ds.qualityReport.duplicateRowsDropped, 1);
        expect(ds.records.length, 2);
        expect(ds.records.first.revenue?.amount, 50.0);
        expect(ds.records.first.revenue?.currencyCode, 'QAR');
      },
    );

    test('ingests real binary .xlsx Excel workbook bytes end-to-end', () {
      final tenant = enterpriseTenant();
      final wb = xl.Excel.createExcel();
      final sheet = wb['Sales_Dec'];
      wb.delete('Sheet1');
      sheet.appendRow([
        xl.TextCellValue('Date'),
        xl.TextCellValue('Branch'),
        xl.TextCellValue('Item Name'),
        xl.TextCellValue('Units'),
        xl.TextCellValue('Revenue'),
      ]);
      sheet.appendRow([
        xl.TextCellValue('2026-12-03'),
        xl.TextCellValue('Doha Pearl'),
        xl.TextCellValue('Espresso Roast'),
        xl.IntCellValue(4),
        xl.DoubleCellValue(120.0),
      ]);
      final bytes = Uint8List.fromList(wb.encode()!);

      final ds = SmartDataIngestionEngine.ingestBytes(
        tenant: tenant,
        bytes: bytes,
        fileName: 'december_sales.xlsx',
      );

      expect(ds.sourceFormat.name, 'xlsx');
      expect(ds.records.length, 1);
      expect(ds.records.first.branch, 'Doha Pearl');
      expect(ds.records.first.product, 'Espresso Roast');
      expect(ds.records.first.revenue?.amount, 120.0);
    });
  });

  group('Layers 3, 4, 5, 6 & 8: Business Graph, Cross-Filter, Root-Cause & Projection', () {
    test('builds relational edges, enriches external COGS, detects margin leak, and projects horizons', () {
      final tenant = enterpriseTenant();
      final now = DateTime.now();

      final biz = BusinessModel(
        id: 'biz_lusail_01',
        bossName: 'Tariq Al-Mansoori',
        businessName: 'Lusail Roasters',
        phone: '+97470454450',
        bossPin: '1234',
        businessType: BusinessType.restaurant,
        currencyCode: 'QAR',
        planName: 'Enterprise Plan',
        monthlyFeeUGX: 499.0,
        amountPaidUGX: 499.0,
        branches: [
          BranchModel(
            id: 'b_lusail',
            name: 'Lusail',
            openTime: '07:00',
            closeTime: '23:00',
            workers: [],
          ),
          BranchModel(
            id: 'b_doha',
            name: 'Doha',
            openTime: '07:00',
            closeTime: '23:00',
            workers: [],
          ),
        ],
      );

      final items = [
        CatalogItemModel(
          id: 'item_latte',
          branchId: 'b_lusail',
          name: 'Spanish Latte',
          category: 'Beverages',
          costPriceUGX: 8.0,
          sellingPriceUGX: 25.0,
          stockQty: 100,
          unitsSold: 40,
        ),
        CatalogItemModel(
          id: 'item_loss',
          branchId: 'b_doha',
          name: 'Promo Croissant',
          category: 'Bakery',
          costPriceUGX: 18.0,
          sellingPriceUGX: 12.0,
          stockQty: 50,
          unitsSold: 10,
        ),
      ];

      final receipts = <PosReceiptModel>[
        PosReceiptModel(
          id: 'rec_1',
          receiptNumber: 'INV-1001',
          businessId: 'biz_lusail_01',
          branchId: 'b_lusail',
          branchName: 'Lusail',
          cashierName: 'Amina',
          customerName: 'Corporate Client A',
          paymentMethod: PaymentMethod.bankCard,
          subtotalUGX: 250.0,
          finalTotalUGX: 250.0,
          currencyCode: 'QAR',
          createdAt: now.subtract(const Duration(days: 2)),
          items: const [
            ReceiptLineItem(
              itemId: 'item_latte',
              name: 'Spanish Latte',
              category: 'Beverages',
              quantity: 10,
              unitPriceUGX: 25.0,
            ),
          ],
        ),
        PosReceiptModel(
          id: 'rec_2',
          receiptNumber: 'INV-1002',
          businessId: 'biz_lusail_01',
          branchId: 'b_doha',
          branchName: 'Doha',
          cashierName: 'Omar',
          customerName: 'Walk-in',
          paymentMethod: PaymentMethod.cash,
          subtotalUGX: 120.0,
          finalTotalUGX: 120.0,
          currencyCode: 'QAR',
          createdAt: now.subtract(const Duration(days: 1)),
          items: const [
            ReceiptLineItem(
              itemId: 'item_loss',
              name: 'Promo Croissant',
              category: 'Bakery',
              quantity: 10,
              unitPriceUGX: 12.0,
            ),
          ],
        ),
      ];

      final externalCsv = SmartDataIngestionEngine.ingestCsvText(
        tenant: tenant,
        csvText:
            'Date,Branch,Product,Qty,Revenue\n${now.toIso8601String()},Lusail,Spanish Latte,4,100',
        sourceName: 'delivery_partner.csv',
      );

      final graph = BusinessGraphEngine.buildGraph(
        tenant: tenant,
        business: biz,
        internalRecords: const <DailyRecordModel>[],
        internalItems: items,
        internalReceipts: receipts,
        externalDatasets: [externalCsv],
      );

      // Verify total revenue: 250 (Lusail POS) + 120 (Doha POS) + 100 (External CSV) = 470 QAR
      expect(graph.totalRevenue.amount, 470.0);
      // Verify auto-enriched COGS on external CSV: (4 * 8 = 32) + 80 + 180 = 292 QAR
      expect(graph.totalCogs.amount, 292.0);
      // Verify relational edges exist
      expect(
        graph.edges.any(
          (e) =>
              e.fromNodeId == 'branch:Lusail' &&
              e.relationType == 'SOLD_PRODUCT' &&
              e.toNodeId == 'product:Spanish Latte',
        ),
        isTrue,
      );
      expect(
        graph.edges.any(
          (e) =>
              e.fromNodeId == 'customer:Corporate Client A' &&
              e.relationType == 'PURCHASED' &&
              e.toNodeId == 'product:Spanish Latte',
        ),
        isTrue,
      );
      // Verify BiFilterContext cross-filtering
      final filter = BiFilterContext()..toggleBranch('Lusail');
      final lusailOnly = filter.applyTo(graph.unifiedTransactions);
      expect(lusailOnly.length, 2);
      // Verify RootCauseEngine detects below-cost SKU ("Promo Croissant") and Doha branch margin leak
      final rc = RootCauseEngine.analyze(tenant: tenant, graph: graph);
      expect(rc.findings.any((f) => f.findingId == 'RC-SKU-LOSS'), isTrue);
      expect(rc.findings.any((f) => f.findingId == 'RC-BRANCH-Doha'), isTrue);
      // Verify ForecastEngine projections & What-If scenario
      final baseForecast = ForecastEngine.generateForecast(
        tenant: tenant,
        graph: graph,
      );
      final hikeForecast = ForecastEngine.generateForecast(
        tenant: tenant,
        graph: graph,
        scenario: const WhatIfScenarioInput(priceChangePercent: 5.0),
      );
      expect(baseForecast.horizons.length, 4);
      expect(
        hikeForecast.horizon(30).projectedRevenue.amount,
        greaterThan(baseForecast.horizon(30).projectedRevenue.amount),
      );
      // Verify Autonomous Morning Briefing
      final briefing = AutonomousBriefingScheduler.generateMorningBriefing(
        tenant: tenant,
        businessName: 'Lusail Roasters',
        graph: graph,
      );
      expect(briefing.formattedMessage, contains('Lusail Roasters'));
      expect(briefing.confidencePercent, greaterThan(0));
    });
  });
}
