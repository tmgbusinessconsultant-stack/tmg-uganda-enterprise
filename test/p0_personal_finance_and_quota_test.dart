import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/governance/tmg_dynamic_quota_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_p0_test_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          return tempDir.path;
        });
    TmgDynamicQuotaService.resetToDefaults();
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('P0: Personal finance isolation, net worth, dynamic quotas & Hive persistence', () async {
    final store = TmgStore();
    await store.initOfflineStorage();

    // 1. Personal Wallets, Transactions, Goals, Debts isolated by userId
    final w1 = store.addPersonalWallet(
      name: 'Personal Cash',
      currencyCode: 'USD',
      initialBalance: 1000,
      userId: 'user_alice',
    );
    store.addPersonalWallet(
      name: 'Bob Wallet',
      currencyCode: 'USD',
      initialBalance: 5000,
      userId: 'user_bob',
    );

    expect(store.personalWalletsForUser('user_alice').length, 1);
    expect(store.personalWalletsForUser('user_bob').length, 1);

    final txErr = store.recordPersonalTransaction(
      walletId: w1.id,
      type: 'expense',
      amount: 250,
      category: 'Groceries',
      userId: 'user_alice',
    );
    expect(txErr, isNull);
    expect(store.personalWalletsForUser('user_alice').first.balance, 750);

    store.addPersonalGoal(
      title: 'Emergency Fund',
      targetAmount: 3000,
      savedAmount: 750,
      userId: 'user_alice',
    );
    store.addPersonalDebt(
      counterparty: 'Friend Loan',
      direction: 'owed_to_me',
      principalAmount: 200,
      userId: 'user_alice',
    );
    store.addPersonalDebt(
      counterparty: 'Credit Card',
      direction: 'owed_by_me',
      principalAmount: 150,
      userId: 'user_alice',
    );

    // Net worth = 750 + 200 - 150 = 800
    expect(store.personalNetWorth('user_alice'), 800);

    // 2. Dynamic Quota Check: Personal Free = 25 docs, 10 scans/month
    store.setPersonalSubscriptionTier('personal_free');
    for (var i = 0; i < 10; i++) {
      final res = store.addVaultDocument(
        title: 'Scan $i',
        scope: 'personal',
        ownerId: 'user_alice',
        isScannedOcr: true,
      );
      expect(res.allowed, isTrue);
    }

    // 11th scan on Personal Free must be blocked
    final blockedScan = store.addVaultDocument(
      title: 'Scan 11',
      scope: 'personal',
      ownerId: 'user_alice',
      isScannedOcr: true,
    );
    expect(blockedScan.allowed, isFalse);
    expect(blockedScan.recommendedUpgradeTier, 'personal_premium');

    // Fill up remaining 15 non-scan docs to reach 25 limit
    for (var i = 10; i < 25; i++) {
      final res = store.addVaultDocument(
        title: 'Doc $i',
        scope: 'personal',
        ownerId: 'user_alice',
        isScannedOcr: false,
      );
      expect(res.allowed, isTrue);
    }

    // 26th document must be blocked on Personal Free
    final blockedDoc = store.addVaultDocument(
      title: 'Doc 26',
      scope: 'personal',
      ownerId: 'user_alice',
    );
    expect(blockedDoc.allowed, isFalse);

    // Upgrade to Personal Premium ($9/mo) unlocks unlimited docs & scans
    store.setPersonalSubscriptionTier('personal_premium');
    final unlocked = store.addVaultDocument(
      title: 'Doc 26 Unlocked',
      scope: 'personal',
      ownerId: 'user_alice',
      isScannedOcr: true,
    );
    expect(unlocked.allowed, isTrue);

    // 3. Dynamic Firestore platform_config/pricing_v2 override test
    TmgDynamicQuotaService.applyPlatformPricingConfig({
      'tiers': {
        'personal_free': {
          'displayName': 'Personal Free',
          'monthlyPriceUsd': 0,
          'yearlyPriceUsd': 0,
          'maxDocuments': 30,
          'maxScansPerMonth': 15,
          'maxFileSizeMb': 15,
        },
      },
    });
    expect(
      TmgDynamicQuotaService.resolveTier('personal_free').maxDocuments,
      30,
    );

    // 4. Hive disk reload verification
    await store.flushStorage();
    final reloadedStore = TmgStore();
    await reloadedStore.initOfflineStorage();
    expect(
      reloadedStore.personalWalletsForUser('user_alice').first.balance,
      750,
    );
    expect(
      reloadedStore.personalGoalsForUser('user_alice').first.title,
      'Emergency Fund',
    );
    expect(
      reloadedStore
          .vaultDocumentsForScope(scope: 'personal', ownerId: 'user_alice')
          .length,
      26,
    );
    expect(reloadedStore.activePersonalTier, 'personal_premium');
  });
}
