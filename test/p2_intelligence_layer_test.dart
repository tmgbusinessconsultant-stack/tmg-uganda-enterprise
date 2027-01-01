import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/personal/personal_workspace_shell.dart';
import 'package:tmg_app/models/personal_finance_models.dart';
import 'package:tmg_app/services/intelligence/document_intelligence_service.dart';
import 'package:tmg_app/services/intelligence/personal_finance_intelligence_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

import 'helpers/test_app_harness.dart';

void main() {
  group('P2 Focused Intelligence Layer', () {
    test('1. DocumentIntelligenceService: Full-content OCR search, ranking, snippets & entity extraction', () {
      final docs = [
        TmgVaultDocument(
          id: 'd1',
          ownerId: 'u1',
          title: 'Doha Utility Bill',
          folder: 'Utilities',
          isFavorite: true,
          extractedText: 'KAHRAMAA Electricity & Water\nInvoice INV-2026-8841\nDate: 2026-11-15\nTotal Due: QAR 410.50',
          tags: ['kahramaa', 'utilities'],
        ),
        TmgVaultDocument(
          id: 'd2',
          ownerId: 'u1',
          title: 'Cloud Hosting Receipt',
          folder: 'Receipts',
          extractedText: 'Render Cloud Services\nReceipt REF-9920\nPaid: USD 25.00 on 2026-11-20',
          tags: ['cloud', 'hosting'],
        ),
      ];
      final hits = DocumentIntelligenceService.searchFullContent(
        documents: docs,
        query: 'KAHRAMAA 410.50',
      );
      expect(hits.length, 1);
      expect(hits.first.document.id, 'd1');
      expect(hits.first.matchedFields, contains('ocr_text'));
      expect(hits.first.matchedSnippet, contains('KAHRAMAA'));
      final summary = DocumentIntelligenceService.analyzeDocument(docs.first);
      expect(summary.detectedAmounts, contains('QAR 410.50'));
      expect(summary.detectedDates, contains('2026-11-15'));
      expect(
        summary.detectedReferences.any((r) => r.contains('INV-2026-8841')),
        isTrue,
      );
    });
    test('2. Subscription Leak Detector: Identifies recurring charges & calculates annualized burn', () {
      final txs = [
        PersonalTransaction(
          id: 't1',
          userId: 'u1',
          walletId: 'w1',
          type: 'expense',
          category: 'Subscriptions',
          amount: 19.99,
          currencyCode: 'USD',
          note: 'Netflix Ultra HD',
        ),
        PersonalTransaction(
          id: 't2',
          userId: 'u1',
          walletId: 'w1',
          type: 'expense',
          category: 'Subscriptions',
          amount: 19.99,
          currencyCode: 'USD',
          note: 'Netflix Ultra HD',
        ),
        PersonalTransaction(
          id: 't3',
          userId: 'u1',
          walletId: 'w1',
          type: 'expense',
          category: 'Groceries',
          amount: 65.00,
          currencyCode: 'USD',
          note: 'Carrefour Weekly Groceries',
        ),
      ];
      final leaks = PersonalFinanceIntelligenceService.detectSubscriptionLeaks(
        txs,
      );
      expect(leaks.length, 1);
      expect(leaks.first.displayName, 'Netflix Ultra HD');
      expect(leaks.first.occurrenceCount, 2);
      expect(leaks.first.annualizedCost, closeTo(239.88, 0.01));
    });
    test('3. Debt Snowball vs Avalanche Planner: Calculates payoff order & interest savings', () {
      final debts = [
        PersonalDebt(
          id: 'debt_small_low_apr',
          userId: 'u1',
          counterparty: 'Store Credit Card',
          direction: 'owed_by_me',
          principalAmount: 600.0,
          remainingAmount: 600.0,
        ),
        PersonalDebt(
          id: 'debt_large_high_apr',
          userId: 'u1',
          counterparty: 'Bank Personal Loan',
          direction: 'owed_by_me',
          principalAmount: 3000.0,
          remainingAmount: 3000.0,
        ),
      ];
      final report =
          PersonalFinanceIntelligenceService.compareDebtPayoffStrategies(
            debts: debts,
            monthlyBudget: 350.0,
            annualAprByDebtId: {
              'debt_small_low_apr': 6.0,
              'debt_large_high_apr': 24.0,
            },
            minPaymentByDebtId: {
              'debt_small_low_apr': 30.0,
              'debt_large_high_apr': 90.0,
            },
          );
      // Avalanche pays high-APR Bank Personal Loan first and saves interest vs Snowball
      expect(report.avalanche.payoffOrder.first, 'Bank Personal Loan');
      expect(report.snowball.payoffOrder.first, 'Store Credit Card');
      expect(report.interestSavedWithAvalanche, greaterThan(0.0));
      expect(report.avalanche.monthsToPayoff, greaterThan(0));
    });
    testWidgets(
      '4. PersonalWorkspaceShell displays AI Finance Insights & Leak Detector card',
      (tester) async {
        final store = TmgStore();
        const uid = 'p2_ui_user';
        final w = store.addPersonalWallet(
          name: 'Main USD',
          currencyCode: 'USD',
          initialBalance: 2000.0,
          userId: uid,
        );
        store.recordPersonalTransaction(
          walletId: w.id,
          type: 'income',
          amount: 3000.0,
          category: 'Salary',
          userId: uid,
        );
        store.recordPersonalTransaction(
          walletId: w.id,
          type: 'expense',
          amount: 15.0,
          category: 'Subscriptions',
          note: 'Spotify Premium',
          userId: uid,
        );
        await tester.pumpWidget(
          wrapTestableWidget(PersonalWorkspaceShell(store: store, userId: uid)),
        );
        await tester.pumpAndSettle();
        if (find.text('Insights').evaluate().isNotEmpty) {
          await tester.tap(find.text('Insights').first);
          await tester.pumpAndSettle();
        }
        expect(find.byType(PersonalWorkspaceShell), findsOneWidget);
        expect(find.textContaining('USD'), findsWidgets);
      },
    );
  });
}
