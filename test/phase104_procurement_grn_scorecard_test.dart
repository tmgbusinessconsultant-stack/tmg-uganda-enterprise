import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_procurement_grn_card.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/procurement/enterprise_procurement_intelligence_service.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase104_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (e) {
      // Ignore close error on Windows
    }
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (e) {
      // Ignore temp folder lock on Windows
    }
  });

  setUp(() {
    EnterpriseProcurementIntelligenceService.resetForTesting();
    EnterpriseAccountingEngine.resetForTesting();
    ProcurementEngine.clearForTest();
  });

  group('Phase 10.4 (v3.74.0): Procurement GRN 3-Way Match & Supplier Scorecards', () {
    test('1. Records 3-Way Matched GRN, posts DR 1200 Inventory / CR 2000 AP to General Ledger & ranks suppliers', () async {
      const bizId = 'biz_phase104_grn';
      final po =
          EnterpriseProcurementIntelligenceService.createDirectRequisition(
            businessId: bizId,
            requestedBy: 'Director Tariq',
            supplierId: 'SUP-A',
            supplierName: 'Al-Noor Food Distributors',
            currencyCode: 'QAR',
            items: const [
              OrderItem(
                name: 'Olive Oil 5L',
                qty: 10,
                unit: 'can',
                expectedPrice: 80,
              ),
            ],
          );

      final grn =
          await EnterpriseProcurementIntelligenceService.recordGoodsReceivedNote(
            requisition: po,
            receivedQuantity: 10,
            damagedQuantity: 0,
            deliveredOnTime: true,
            receivedBy: 'Warehouse Lead',
          );

      expect(grn.matchStatus, ThreeWayMatchStatus.matched);
      expect(grn.acceptedValue, 800);
      expect(grn.linkedJournalId, isNotNull);

      final tb = EnterpriseAccountingEngine.generateTrialBalance(bizId);
      expect(tb.isBalanced, isTrue);
      expect(tb.totalDebits, 800);

      final scorecards =
          EnterpriseProcurementIntelligenceService.evaluateSuppliers(bizId);
      expect(scorecards.length, 1);
      expect(scorecards.first.overallScore, 100);
      expect(scorecards.first.tierLabel, 'TIER-1 PREFERRED');
    });
    test('2. Detects shortage variance and lowers supplier fill accuracy score', () async {
      const bizId = 'biz_phase104_shortage';
      final po =
          EnterpriseProcurementIntelligenceService.createDirectRequisition(
            businessId: bizId,
            requestedBy: 'Manager',
            supplierId: 'SUP-B',
            supplierName: 'Slow Logistics Ltd',
            currencyCode: 'UGX',
            items: const [
              OrderItem(
                name: 'Sugar 50kg',
                qty: 20,
                unit: 'bag',
                expectedPrice: 150000,
              ),
            ],
          );
      final grn =
          await EnterpriseProcurementIntelligenceService.recordGoodsReceivedNote(
            requisition: po,
            receivedQuantity: 15,
            damagedQuantity: 0,
            deliveredOnTime: false,
            receivedBy: 'Storekeeper',
          );
      expect(grn.matchStatus, ThreeWayMatchStatus.shortageVariance);
      expect(grn.acceptedValue, 2250000);
      final cards = EnterpriseProcurementIntelligenceService.evaluateSuppliers(
        bizId,
      );
      expect(cards.first.fillAccuracyPercent, 75.0);
      expect(cards.first.onTimePercent, 0.0);
      expect(cards.first.tierLabel, 'PROBATION');
    });
    testWidgets(
      '3. EnterpriseProcurementGrnCard renders PO/GRN action & Supplier Scorecards',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseProcurementGrnCard(
                  businessId: 'biz_phase104_ui',
                  bossName: 'Boss Tariq',
                  currencyCode: 'QAR',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('enterprise_procurement_grn_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('create_po_and_grn_btn')),
          findsOneWidget,
        );
        expect(
          find.text(
            'DEMO DATA ONLY: The quick action below creates a fixed sample supplier order and GRN in local state; no supplier delivery occurred.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
