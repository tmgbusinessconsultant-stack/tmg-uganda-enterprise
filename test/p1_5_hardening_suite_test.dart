import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/personal/personal_workspace_shell.dart';
import 'package:tmg_app/services/automation/personal_automation_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

import 'helpers/test_app_harness.dart';

void main() {
  group('P1.5 Hardening Suite', () {
    test('1. Personal Wallets: CRUD, Inter-Wallet Transfers & Negative Balance Guardrails', () {
      final store = TmgStore();
      const uid = 'user_p15_wallets';
      final cash = store.addPersonalWallet(
        name: 'Daily Cash',
        type: 'Cash',
        currencyCode: 'USD',
        initialBalance: 500.0,
        userId: uid,
      );
      final savings = store.addPersonalWallet(
        name: 'Emergency Reserve',
        type: 'Savings',
        currencyCode: 'USD',
        initialBalance: 1000.0,
        userId: uid,
      );
      final qarWallet = store.addPersonalWallet(
        name: 'Doha QAR Account',
        type: 'Bank',
        currencyCode: 'QAR',
        initialBalance: 2000.0,
        userId: uid,
      );
      expect(
        store.editPersonalWallet(
          walletId: cash.id,
          name: 'Main Pocket Cash',
          userId: uid,
        ),
        isNull,
      );
      expect(
        store
            .personalWalletsForUser(uid)
            .firstWhere((w) => w.id == cash.id)
            .name,
        'Main Pocket Cash',
      );
      final overdraftErr = store.recordPersonalTransaction(
        walletId: cash.id,
        type: 'expense',
        amount: 650.0,
        category: 'Groceries',
        userId: uid,
      );
      expect(overdraftErr, isNotNull);
      expect(
        store
            .personalWalletsForUser(uid)
            .firstWhere((w) => w.id == cash.id)
            .balance,
        500.0,
      );
      expect(
        store.transferPersonalFunds(
          fromWalletId: savings.id,
          toWalletId: cash.id,
          amount: 250.0,
          userId: uid,
        ),
        isNull,
      );
      expect(
        store
            .personalWalletsForUser(uid)
            .firstWhere((w) => w.id == savings.id)
            .balance,
        750.0,
      );
      expect(
        store
            .personalWalletsForUser(uid)
            .firstWhere((w) => w.id == cash.id)
            .balance,
        750.0,
      );
      expect(
        store.transferPersonalFunds(
          fromWalletId: cash.id,
          toWalletId: qarWallet.id,
          amount: 50.0,
          userId: uid,
        ),
        isNotNull,
      );
      expect(
        store.transferPersonalFunds(
          fromWalletId: cash.id,
          toWalletId: savings.id,
          amount: 900.0,
          userId: uid,
        ),
        isNotNull,
      );
      expect(
        store.deletePersonalWallet(walletId: cash.id, userId: uid),
        isNotNull,
      );
      expect(
        store.recordPersonalTransaction(
          walletId: cash.id,
          type: 'expense',
          amount: 750.0,
          category: 'Rent',
          userId: uid,
        ),
        isNull,
      );
      expect(
        store.deletePersonalWallet(walletId: cash.id, userId: uid),
        isNull,
      );
      expect(
        store.personalWalletsForUser(uid).any((w) => w.id == cash.id),
        isFalse,
      );
    });
    test('2. Multi-Currency OCR Receipts: USD, QAR, UGX, EUR, GBP extraction & auto-logging', () {
      final store = TmgStore();
      store.setPersonalSubscriptionTier('personal_premium');
      const uid = 'user_p15_ocr';
      final cases = <Map<String, dynamic>>[
        {
          'title': 'Whole Foods Receipt',
          'ocr': 'Whole Foods Supermarket\nTotal: USD 84.50',
          'cur': 'USD',
          'amt': 84.50,
          'cat': 'Groceries',
        },
        {
          'title': 'Carrefour Doha Villaggio',
          'ocr': 'Carrefour Hypermarket Doha\nGrand Total: QAR 312.75',
          'cur': 'QAR',
          'amt': 312.75,
          'cat': 'Groceries',
        },
        {
          'title': 'Umeme Power Token',
          'ocr': 'UMEME Electricity Utility\nAmount Paid: 145,000 UGX',
          'cur': 'UGX',
          'amt': 145000.0,
          'cat': 'Utilities',
        },
        {
          'title': 'Paris Cafe Lunch',
          'ocr': 'Bistro Paris Restaurant\nTotal: \u20AC42.80',
          'cur': 'EUR',
          'amt': 42.80,
          'cat': 'Dining',
        },
        {
          'title': 'London Pharmacy',
          'ocr': 'Boots Pharmacy UK\nTotal: \u00A329.95',
          'cur': 'GBP',
          'amt': 29.95,
          'cat': 'Healthcare',
        },
      ];
      for (final c in cases) {
        final cur = c['cur'] as String;
        final w = store.addPersonalWallet(
          name: '$cur Wallet',
          currencyCode: cur,
          initialBalance: 500000.0,
          userId: uid,
        );
        final res = PersonalAutomationService.ingestScannedReceipt(
          store: store,
          userId: uid,
          title: c['title'] as String,
          ocrText: c['ocr'] as String,
          autoExpenseWalletId: w.id,
        );
        expect(res.quotaResult.allowed, isTrue);
        expect(res.detectedCurrency, cur);
        expect(res.detectedAmount, c['amt']);
        expect(res.detectedCategory, c['cat']);
        expect(res.transactionLogged, isTrue);
      }
    });
    test('3. Documents: 25-Doc Limit, 10-Scan Monthly Reset, Favorites, Search & Folder Filter', () {
      final store = TmgStore();
      store.setPersonalSubscriptionTier('personal_free');
      const uid = 'user_p15_docs';
      final lastMonth = DateTime(
        DateTime.now().year,
        DateTime.now().month - 1,
        15,
      );
      for (int i = 0; i < 10; i++) {
        final r = store.addVaultDocument(
          title: 'Old Receipt $i',
          scope: 'personal',
          ownerId: uid,
          folder: 'Archive',
          isScannedOcr: true,
          createdAt: lastMonth,
        );
        expect(r.allowed, isTrue);
      }
      for (int i = 0; i < 10; i++) {
        final r = store.addVaultDocument(
          title: 'Current Scan $i',
          scope: 'personal',
          ownerId: uid,
          folder: 'Receipts',
          isScannedOcr: true,
          extractedText: i == 3
              ? 'Qatar Airways Ticket 9981'
              : 'Standard receipt',
        );
        expect(r.allowed, isTrue);
      }
      final scan11 = store.addVaultDocument(
        title: 'Current Scan 11',
        scope: 'personal',
        ownerId: uid,
        folder: 'Receipts',
        isScannedOcr: true,
      );
      expect(scan11.allowed, isFalse);
      for (int i = 0; i < 5; i++) {
        final r = store.addVaultDocument(
          title: 'Contract $i',
          scope: 'personal',
          ownerId: uid,
          folder: 'Legal',
          isScannedOcr: false,
        );
        expect(r.allowed, isTrue);
      }
      final doc26 = store.addVaultDocument(
        title: 'Blocked Doc 26',
        scope: 'personal',
        ownerId: uid,
        folder: 'Legal',
      );
      expect(doc26.allowed, isFalse);
      final targetDoc = store
          .vaultDocumentsForScope(scope: 'personal', ownerId: uid)
          .firstWhere((d) => d.title == 'Current Scan 3');
      expect(store.toggleVaultDocumentFavorite(targetDoc.id), isTrue);
      final favMatches = store.searchVaultDocuments(
        scope: 'personal',
        ownerId: uid,
        favoritesOnly: true,
      );
      expect(favMatches.length, 1);
      expect(favMatches.first.id, targetDoc.id);
      final folderMatches = store.searchVaultDocuments(
        scope: 'personal',
        ownerId: uid,
        folder: 'Legal',
      );
      expect(folderMatches.length, 5);
      final textMatches = store.searchVaultDocuments(
        scope: 'personal',
        ownerId: uid,
        query: 'Qatar Airways',
      );
      expect(textMatches.length, 1);
    });
    test('4. Upgrade Path: Personal Free -> Personal Premium -> Business with Zero Data Loss', () {
      final store = TmgStore();
      store.setPersonalSubscriptionTier('personal_free');
      const uid = 'user_p15_upgrade';
      final w = store.addPersonalWallet(
        name: 'Consultant Checking',
        currencyCode: 'USD',
        initialBalance: 3200.0,
        userId: uid,
      );
      store.recordPersonalTransaction(
        walletId: w.id,
        type: 'income',
        amount: 800.0,
        category: 'Freelance & Consulting',
        userId: uid,
      );
      for (int i = 0; i < 25; i++) {
        expect(
          store
              .addVaultDocument(
                title: 'Free Doc $i',
                scope: 'personal',
                ownerId: uid,
              )
              .allowed,
          isTrue,
        );
      }
      expect(
        store
            .addVaultDocument(title: 'Doc 26', scope: 'personal', ownerId: uid)
            .allowed,
        isFalse,
      );
      store.setPersonalSubscriptionTier('personal_premium');
      expect(
        store
            .addVaultDocument(
              title: 'Doc 26 Unlimited',
              scope: 'personal',
              ownerId: uid,
            )
            .allowed,
        isTrue,
      );
      expect(store.personalNetWorth(uid), 4000.0);
      expect(
        store.vaultDocumentsForScope(scope: 'personal', ownerId: uid).length,
        26,
      );
      store.setPersonalSubscriptionTier('business');
      final bizDocRes = store.addVaultDocument(
        title: 'Enterprise SLA Contract',
        scope: 'business',
        folder: 'Compliance',
      );
      expect(bizDocRes.allowed, isTrue);
      expect(store.personalNetWorth(uid), 4000.0);
      expect(store.personalTransactionsForUser(uid).length, 1);
      expect(
        store.vaultDocumentsForScope(scope: 'personal', ownerId: uid).length,
        26,
      );
      expect(
        store
            .vaultDocumentsForScope(scope: 'business')
            .any((d) => d.title == 'Enterprise SLA Contract'),
        isTrue,
      );
    });
    testWidgets(
      '5. Standardized Widget Harness renders PersonalWorkspaceShell cleanly',
      (tester) async {
        final store = TmgStore();
        await tester.pumpWidget(
          wrapTestableWidget(
            PersonalWorkspaceShell(store: store, userId: 'ui_p15_user'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('PERSONAL NET WORTH'), findsOneWidget);
        expect(find.text('Finance Hub'), findsOneWidget);
        expect(find.text('Document Vault'), findsOneWidget);
      },
    );
  });
}
