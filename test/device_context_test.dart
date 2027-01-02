import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/device_context.dart';
import 'package:tmg_app/core/config/country_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test('Qatar device, English language stays English', () {
    final d = DeviceDetector.resolve(
      timeZoneName: 'Arabian Standard Time',
      offsetMinutes: 180,
      localeCountry: 'US',
      localeLanguage: 'en',
    );
    expect(d.country.iso, 'QA');
    expect(d.languageCode, 'en');
  });
  test('Kampala device detects Uganda', () {
    final d = DeviceDetector.resolve(
      timeZoneName: 'Africa/Kampala',
      offsetMinutes: 180,
      localeLanguage: 'lg',
    );
    expect(d.country.iso, 'UG');
    expect(d.languageCode, 'lg');
  });
  test('ambiguous GMT+03 uses locale, never guesses', () {
    final d = DeviceDetector.resolve(
      timeZoneName: 'GMT+03:00',
      offsetMinutes: 180,
      localeCountry: 'KE',
      localeLanguage: 'sw',
    );
    expect(d.country.iso, 'KE');
    expect(d.source, 'locale');
  });
  test('no signals falls back neutral US', () {
    final d = DeviceDetector.resolve(timeZoneName: 'GMT', offsetMinutes: 0);
    expect(d.country.iso, 'US');
    expect(d.source, 'fallback');
  });

  test('detected country seeds a fresh store once', () {
    final store = TmgStore();
    store.seedDetectedLocale(CountryRegistry.byIso('KE'), lock: true);
    expect(store.activeCountry.iso, 'KE');
    expect(store.defaultAdminCurrencyCode, 'KES');
    expect(store.platformLocaleChosen, isTrue);
    store.seedDetectedLocale(CountryRegistry.byIso('QA'), lock: true);
    expect(store.activeCountry.iso, 'KE');
  });
  test('fallback guess applies but does not lock', () {
    final store = TmgStore();
    store.seedDetectedLocale(CountryRegistry.byIso('US'), lock: false);
    expect(store.activeCountry.iso, 'US');
    expect(store.platformLocaleChosen, isFalse);
    store.seedDetectedLocale(CountryRegistry.byIso('QA'), lock: true);
    expect(store.activeCountry.iso, 'QA');
    expect(store.defaultAdminCurrencyCode, 'QAR');
  });
  test('user choice beats later detection', () {
    final store = TmgStore();
    store.setCountry('UG');
    store.seedDetectedLocale(CountryRegistry.byIso('QA'), lock: true);
    expect(store.activeCountry.iso, 'UG');
  });
}
