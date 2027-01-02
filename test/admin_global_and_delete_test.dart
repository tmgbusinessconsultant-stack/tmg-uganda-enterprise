import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_admin_glob_');
    Hive.init(dir.path);
  });
  test(
    'Super Admin Global World Mode Switcher & Safe Client Workspace Deletion',
    () {
      final store = TmgStore();
      final initialCount = store.businesses.length;
      // 1. Switch to Global World App mode (QAR / USD)
      store.setGlobalMarketMode(isGlobal: true, defaultCurrency: 'QAR');
      expect(store.isGlobalMarket, isTrue);
      expect(store.defaultAdminCurrencyCode, 'QAR');
      expect(
        store.activeBusiness.currencyCode,
        'QAR',
      ); // empty fallback mirrors platform default
      // 2. Register a test client and delete it cleanly via Super Admin
      final err = store.tryRegisterAndLoginBoss(
        bossName: 'Doha Test Client',
        phone: '+97455009988',
        bossPin: '4829',
        type: BusinessType.rentals,
        planName: 'Business Plan',
        feeUGX: 180,
        currencyCode: 'QAR',
        countryCode: 'QA',
        dialCode: '+974',
        branchName: 'West Bay Tower',
        openTime: '08:00',
        closeTime: '22:00',
        workerName: 'Tariq',
        workerPin: '7391',
        payNowWithMoMo: true,
        momoTransactionRef: 'PAYPAL-9988',
        deferAutoLogin: true,
      );
      expect(err, isNull);
      expect(store.businesses.length, initialCount + 1);
      final created = store.businesses.last;
      final delErr = store.deleteClientBusiness(created.id);
      expect(delErr, isNull);
      expect(store.businesses.length, initialCount);
      expect(
        store.healthAuditTrail.any((l) => l.contains('ADMIN_DELETE_CLIENT')),
        isTrue,
      );
    },
  );
}
