import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/dashboard/widgets/statutory_tax_reconciliation_card.dart';
import 'package:tmg_app/services/finance/statutory_tax_and_reconciliation_engine.dart';
void main() {
  setUp(() {
    StatutoryTaxAndReconciliationEngine.resetForTest();
  });
  test('Regional tax schedule computes Uganda 18% VAT vs Qatar 0% VAT accurately', () {
    final ugSummary = StatutoryTaxAndReconciliationEngine.computeTaxSchedule(
      businessId: 'biz_ug',
      currencyCode: 'UGX',
      grossTaxableSales: 1000000,
      taxablePurchases: 400000,
    );
    expect(ugSummary.jurisdiction.code, 'UG');
    expect(ugSummary.netVatPayable, closeTo(108000, 0.01));
    final qaSummary = StatutoryTaxAndReconciliationEngine.computeTaxSchedule(
      businessId: 'biz_qa',
      currencyCode: 'QAR',
      grossTaxableSales: 100000,
      taxablePurchases: 40000,
    );
    expect(qaSummary.jurisdiction.code, 'QA');
    expect(qaSummary.netVatPayable, 0.0);
  });
  test('Settlement reconciliation detects matched vs variance batches', () {
    final ok = StatutoryTaxAndReconciliationEngine.recordReconciliation(
      businessId: 'biz_1',
      actorName: 'Daniel',
      channel: 'MTN MoMo',
      reference: 'MOMO-01',
      ledgerExpected: 500000,
      statementSettled: 500000,
    );
    expect(ok.isMatched, isTrue);
    final diff = StatutoryTaxAndReconciliationEngine.recordReconciliation(
      businessId: 'biz_1',
      actorName: 'Daniel',
      channel: 'Bank Settlement',
      reference: 'BNK-02',
      ledgerExpected: 500000,
      statementSettled: 495000,
    );
    expect(diff.isMatched, isFalse);
    expect(diff.variance, -5000);
  });
  testWidgets('StatutoryTaxReconciliationCard switches tax jurisdiction and reconciles batch', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatutoryTaxReconciliationCard(
              businessId: 'biz_widget',
              bossName: 'Daniel',
              currencyCode: 'UGX',
            ),
          ),
        ),
      ),
    );
    expect(find.text('Statutory Regional Tax Engine & Bank / MoMo Reconciliation'), findsOneWidget);
    await tester.tap(find.text('Qatar (GTA Dhareeba)'));
    await tester.pumpAndSettle();
    expect(find.text('VAT Rate: 0%'), findsOneWidget);
    await tester.tap(find.text('Reconcile Batch'));
    await tester.pumpAndSettle();
    expect(find.text('Reconciled Batches: 1 / 1'), findsOneWidget);
  });
}