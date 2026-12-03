import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/core/utils/currency_service.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/finance/statutory_tax_and_reconciliation_engine.dart';
void main() {
group('P1 Global Foundation: Canonical Money, FX Provenance & IANA Timezones', () {
test('MoneyAmount enforces ISO currency decimal places and minorUnits', () {
final qar = MoneyAmount(amount: 69.5, currencyCode: 'qar');
expect(qar.currencyCode, equals('QAR'));
expect(qar.decimalPlaces, equals(2));
expect(qar.minorUnits, equals(6950));
expect(qar.formatted, equals('QAR 69.50'));
final ugx = MoneyAmount(amount: 50000.4, currencyCode: 'UGX');
expect(ugx.currencyCode, equals('UGX'));
expect(ugx.decimalPlaces, equals(0));
expect(ugx.minorUnits, equals(50000));
expect(ugx.formatted, equals('50,000 UGX'));
});
test('CurrencyService.convertWithProvenance records FX source, version, and UTC timestamp', () {
final ts = DateTime.utc(2026, 12, 2, 12, 0);
CurrencyService.applyDynamicRates(
{'QAR': 3.64, 'UGX': 3700.0},
source: 'qcb_bou_fx_feed',
effectiveAtUtc: ts,
);
final usd = MoneyAmount(amount: 100.0, currencyCode: 'USD');
final conversion = usd.convertTo('QAR');
expect(conversion.converted.currencyCode, equals('QAR'));
expect(conversion.converted.minorUnits, equals(36400));
expect(conversion.provenance.source, equals('qcb_bou_fx_feed'));
expect(conversion.provenance.effectiveAtUtc, equals(ts));
expect(conversion.provenance.isFallback, isFalse);
});
test('CountryTimezoneRegistry & BusinessModel resolve IANA timezones and format UTC timestamps', () {
expect(CountryTimezoneRegistry.defaultTimezoneForCountry('QA'), equals('Asia/Qatar'));
expect(CountryTimezoneRegistry.defaultTimezoneForCountry('UG'), equals('Africa/Kampala'));
final dohaBiz = BusinessModel(
id: 'biz_doha_1',
bossName: 'Doha Retail Group',
phone: '+97470454450',
businessType: BusinessType.retail,
planName: 'Enterprise',
currencyCode: 'QAR',
countryCode: 'QA',
dialCode: '+974',
monthlyFeeUGX: 179,
amountPaidUGX: 179,
branches: const [],
);
expect(dohaBiz.timezoneId, equals('Asia/Qatar'));
expect(dohaBiz.canonicalMonthlyFee, equals(MoneyAmount(amount: 179, currencyCode: 'QAR')));
final utcSample = DateTime.utc(2026, 12, 2, 13, 15);
expect(dohaBiz.formatUtcTimestamp(utcSample), equals('2026-12-02 16:15 (Asia/Qatar)'));
final roundTrip = BusinessModel.fromJson(dohaBiz.toJson());
expect(roundTrip.timezoneId, equals('Asia/Qatar'));
});
});
}
