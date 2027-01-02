import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_locale_arch_');
    Hive.init(dir.path);
  });
  test('Client-First Country, Dial Code & Currency Architecture: Uganda UGX & Qatar QAR coexist without currency bleed', () {
    final store = TmgStore();
    // 1. Register Uganda client (+256 / UGX)
    store.registerNewClient(
      bossName: 'Kampala Retail Ltd',
      phone: '+256772111222',
      type: BusinessType.retail,
      planName: 'Business Plan',
      feeUGX: 50000,
      initialPaidUGX: 50000,
      branchName: 'Kampala Central',
      openTime: '08:00',
      closeTime: '20:00',
      currencyCode: 'UGX',
      countryCode: 'UG',
      dialCode: '+256',
      bossPin: '4829',
      managerPin: '6193',
    );
    final ugBiz = store.activeBusiness;
    expect(ugBiz.currencyCode, 'UGX');
    expect(ugBiz.dialCode, '+256');
    // 2. Switch Admin global defaults to Qatar (QA / QAR) and register a Doha client (+974 / QAR)
    store.setDefaultPlatformLocale(countryCode: 'QA', currencyCode: 'QAR');
    store.registerNewClient(
      bossName: 'Doha Properties WLL',
      phone: '+97455112233',
      type: BusinessType.rentals,
      planName: 'Enterprise Plan',
      feeUGX: 500,
      initialPaidUGX: 500,
      branchName: 'Lusail Marina',
      openTime: '08:00',
      closeTime: '22:00',
      currencyCode: 'QAR',
      countryCode: 'QA',
      dialCode: '+974',
      bossPin: '4829',
      managerPin: '6193',
    );
    final qaBiz = store.activeBusiness;
    expect(qaBiz.currencyCode, 'QAR');
    expect(qaBiz.dialCode, '+974');
    // 3. Uganda client MUST remain UGX / +256 (never overwritten to QAR!)
    final persistedUg = store.businesses.firstWhere((b) => b.id == ugBiz.id);
    expect(persistedUg.currencyCode, 'UGX');
    expect(persistedUg.dialCode, '+256');
    // 4. Fleet collected summary separates currencies instead of summing UGX + QAR into one number
    final summary = store.formatFleetCurrencyTotals(
      store.fleetCollectedByCurrency(),
    );
    expect(summary, contains('UGX'));
    expect(summary, contains('QAR'));
  });
}
