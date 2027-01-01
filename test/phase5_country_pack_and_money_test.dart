import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/country_pack_registry.dart';

void main() {
  group(
    'Phase 5: Canonical ISO-4217 Precision & Global Country Pack Registry',
    () {
      test('1. Enforces exact 0, 2, and 3 decimal minor-unit conversions across global currencies', () {
        // 0-decimal currency (UGX)
        final ugx = CountryPackRegistry.currencyFor('UGX');
        expect(ugx.minorUnits, 0);
        expect(ugx.toMinorUnits(15000), 15000);
        expect(ugx.formatMinor(15000), 'UGX 15000');

        // 2-decimal currency (QAR)
        final qar = CountryPackRegistry.currencyFor('QAR');
        expect(qar.minorUnits, 2);
        expect(qar.toMinorUnits(195.50), 19550);
        expect(qar.fromMinorUnits(19550), 195.5);
        expect(qar.formatMinor(19550), 'QAR 195.50');

        // 3-decimal currency (KWD / OMR)
        final kwd = CountryPackRegistry.currencyFor('KWD');
        expect(kwd.minorUnits, 3);
        expect(kwd.toMinorUnits(12.345), 12345);
        expect(kwd.fromMinorUnits(12345), 12.345);
        expect(kwd.formatMinor(12345), 'KWD 12.345');
      });

      test('2. Enforces Gate J regulatory launch readiness & rail eligibility per country', () {
        expect(
          CountryPackRegistry.canOperateLiveMoney(
            countryCode: 'QA',
            currencyCode: 'QAR',
            paymentRailId: 'qpay',
          ),
          isTrue,
        );

        // Unsupported rail in QA must be rejected
        expect(
          CountryPackRegistry.canOperateLiveMoney(
            countryCode: 'QA',
            currencyCode: 'QAR',
            paymentRailId: 'mtn_momo',
          ),
          isFalse,
        );

        // Unregistered country code must fail closed
        expect(
          CountryPackRegistry.canOperateLiveMoney(
            countryCode: 'ZZ',
            currencyCode: 'USD',
          ),
          isFalse,
        );
      });
    },
  );
}
