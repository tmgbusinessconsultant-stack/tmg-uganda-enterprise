import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/country_profile.dart';
import 'package:tmg_app/core/utils/country_dial_service.dart';
import 'package:tmg_app/core/utils/currency_service.dart';

void main() {
  group(
    'Phase 1 Foundation: Market, Currency & Dial Code Single Source of Truth',
    () {
      test('1. Uganda market resolves to UGX + +256', () {
        final info = CountryRegistry.byIso('UG');
        expect(info.currencyCode, 'UGX');
        expect(info.dialCode, '+256');
        expect(CurrencyService.format(50000, 'UGX'), '50,000 UGX');
      });

      test('2. Qatar currency/region resolves to QAR + +974', () {
        final info = CountryRegistry.byIso('QA');
        expect(info.currencyCode, 'QAR');
        expect(info.dialCode, '+974');
        expect(CurrencyService.format(69, 'QAR'), 'QAR 69');
      });

      test('3. Global default market resolves to USD + +1', () {
        final info = CountryRegistry.byIso('US');
        expect(info.currencyCode, 'USD');
        expect(info.dialCode, '+1');
        expect(CurrencyService.format(19, 'USD'), 'USD 19');
      });

      test(
        '4. Currency change UGX -> QAR -> USD updates dial code immediately',
        () {
          expect(CountryDialService.byCurrency('UGX').dialCode, '+256');
          expect(CountryDialService.byCurrency('QAR').dialCode, '+974');
          expect(CountryDialService.byCurrency('USD').dialCode, '+1');
        },
      );

      test('5. Exact CEO Plan Price Table across USD, QAR & UGX', () {
        // Starter: 9 / 33 / 20,000
        expect(CurrencyService.planFeeForCurrency('starter', 'USD'), 9);
        expect(CurrencyService.planFeeForCurrency('starter', 'QAR'), 33);
        expect(CurrencyService.planFeeForCurrency('starter', 'UGX'), 20000);

        // Business: 19 / 69 / 50,000
        expect(CurrencyService.planFeeForCurrency('business', 'USD'), 19);
        expect(CurrencyService.planFeeForCurrency('business', 'QAR'), 69);
        expect(CurrencyService.planFeeForCurrency('business', 'UGX'), 50000);

        // Enterprise: 49 / 179 / 180,000
        expect(CurrencyService.planFeeForCurrency('enterprise', 'USD'), 49);
        expect(CurrencyService.planFeeForCurrency('enterprise', 'QAR'), 179);
        expect(CurrencyService.planFeeForCurrency('enterprise', 'UGX'), 180000);

        // Free Trial: 0 / 0 / 0
        expect(CurrencyService.planFeeForCurrency('free', 'USD'), 0);
        expect(CurrencyService.planFeeForCurrency('free', 'QAR'), 0);
        expect(CurrencyService.planFeeForCurrency('free', 'UGX'), 0);
      });

      test('6. Currency change updates activation card labels (Free Trial & Pay Now)', () {
        expect(
          CurrencyService.activationLabelForPlan(
            planKey: 'business',
            currencyCode: 'QAR',
            isPaidNow: false,
          ),
          'Free Trial (QAR 0)',
        );
        expect(
          CurrencyService.activationLabelForPlan(
            planKey: 'business',
            currencyCode: 'QAR',
            isPaidNow: true,
          ),
          'Pay Now (QAR 69)',
        );
        expect(
          CurrencyService.activationLabelForPlan(
            planKey: 'business',
            currencyCode: 'UGX',
            isPaidNow: true,
          ),
          'Pay Now (50,000 UGX)',
        );
        expect(
          CurrencyService.activationLabelForPlan(
            planKey: 'business',
            currencyCode: 'USD',
            isPaidNow: true,
          ),
          'Pay Now (USD 19)',
        );
      });
    },
  );
}
