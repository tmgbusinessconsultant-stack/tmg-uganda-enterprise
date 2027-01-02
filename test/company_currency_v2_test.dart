import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_company_currency_v2_');
    Hive.init(dir.path);
  });

  test('CompanySettings & CurrencyService act as single source of truth across all branches', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');

    await store.updateCompanyCurrency('QAR');
    expect(store.companySettings.currencyCode, 'QAR');
    expect(CurrencyService.currencyCode, 'QAR');
    expect(CurrencyService.format(48300), 'QAR 48,300');

    await store.updateCompanyCurrency('UGX');
    expect(store.companySettings.currencyCode, 'UGX');
    expect(CurrencyService.currencyCode, 'UGX');
    expect(CurrencyService.format(5000), '5,000 UGX');
  });
}
