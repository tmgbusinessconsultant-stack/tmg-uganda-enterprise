import 'dart:ui' as ui;
import '../config/market_config.dart';

class CountryDialInfo {
  final String isoCode;
  final String name;
  final String dialCode;
  final String currencyCode;
  final String sampleLocalNumber;

  const CountryDialInfo({
    required this.isoCode,
    required this.name,
    required this.dialCode,
    required this.currencyCode,
    required this.sampleLocalNumber,
  });

  String get dropdownLabel => '$dialCode ($isoCode)';
}

class CountryDialService {
  static const List<CountryDialInfo> countries = [
    CountryDialInfo(isoCode: 'QA', name: 'Qatar', dialCode: '+974', currencyCode: 'QAR', sampleLocalNumber: '70454450'),
    CountryDialInfo(isoCode: 'UG', name: 'Uganda', dialCode: '+256', currencyCode: 'UGX', sampleLocalNumber: '772123456'),
    CountryDialInfo(isoCode: 'KE', name: 'Kenya', dialCode: '+254', currencyCode: 'KES', sampleLocalNumber: '712345678'),
    CountryDialInfo(isoCode: 'TZ', name: 'Tanzania', dialCode: '+255', currencyCode: 'TZS', sampleLocalNumber: '712345678'),
    CountryDialInfo(isoCode: 'RW', name: 'Rwanda', dialCode: '+250', currencyCode: 'RWF', sampleLocalNumber: '788123456'),
    CountryDialInfo(isoCode: 'AE', name: 'UAE', dialCode: '+971', currencyCode: 'AED', sampleLocalNumber: '501234567'),
    CountryDialInfo(isoCode: 'SA', name: 'Saudi Arabia', dialCode: '+966', currencyCode: 'SAR', sampleLocalNumber: '501234567'),
    CountryDialInfo(isoCode: 'GB', name: 'United Kingdom', dialCode: '+44', currencyCode: 'GBP', sampleLocalNumber: '7700900123'),
    CountryDialInfo(isoCode: 'US', name: 'United States / Canada', dialCode: '+1', currencyCode: 'USD', sampleLocalNumber: '2025550143'),
    CountryDialInfo(isoCode: 'DE', name: 'Germany / EU', dialCode: '+49', currencyCode: 'EUR', sampleLocalNumber: '15123456789'),
    CountryDialInfo(isoCode: 'FR', name: 'France / EU', dialCode: '+33', currencyCode: 'EUR', sampleLocalNumber: '612345678'),
    CountryDialInfo(isoCode: 'ZA', name: 'South Africa', dialCode: '+27', currencyCode: 'ZAR', sampleLocalNumber: '821234567'),
    CountryDialInfo(isoCode: 'NG', name: 'Nigeria', dialCode: '+234', currencyCode: 'NGN', sampleLocalNumber: '8021234567'),
    CountryDialInfo(isoCode: 'GH', name: 'Ghana', dialCode: '+233', currencyCode: 'USD', sampleLocalNumber: '241234567'),
    CountryDialInfo(isoCode: 'EG', name: 'Egypt', dialCode: '+20', currencyCode: 'USD', sampleLocalNumber: '1001234567'),
    CountryDialInfo(isoCode: 'ET', name: 'Ethiopia', dialCode: '+251', currencyCode: 'USD', sampleLocalNumber: '911234567'),
    CountryDialInfo(isoCode: 'IN', name: 'India', dialCode: '+91', currencyCode: 'INR', sampleLocalNumber: '9876543210'),
    CountryDialInfo(isoCode: 'AU', name: 'Australia', dialCode: '+61', currencyCode: 'AUD', sampleLocalNumber: '412345678'),
    CountryDialInfo(isoCode: 'JP', name: 'Japan', dialCode: '+81', currencyCode: 'USD', sampleLocalNumber: '9012345678'),
    CountryDialInfo(isoCode: 'CN', name: 'China', dialCode: '+86', currencyCode: 'USD', sampleLocalNumber: '13800138000'),
  ];

  static CountryDialInfo byIso(String isoCode) {
    final clean = isoCode.trim().toUpperCase();
    return countries.firstWhere(
      (c) => c.isoCode == clean,
      orElse: () => countries.first,
    );
  }

  static CountryDialInfo byDialCode(String dialCode) {
    final clean = dialCode.trim();
    return countries.firstWhere(
      (c) => c.dialCode == clean,
      orElse: () => countries.first,
    );
  }

  static CountryDialInfo byCurrency(String currencyCode) {
    final clean = currencyCode.trim().toUpperCase();
    if (clean == 'USD') return byIso('US');
    return countries.firstWhere(
      (c) => c.currencyCode == clean,
      orElse: () => countries.first,
    );
  }
  static CountryDialInfo detectDefaultCountry(MarketConfig market) {
    final deviceIso = (ui.PlatformDispatcher.instance.locale.countryCode ?? '').toUpperCase();
    if (deviceIso.isNotEmpty) {
      final matched = countries.where((c) => c.isoCode == deviceIso);
      if (matched.isNotEmpty) {
        if (market.isUganda && deviceIso == 'UG') return matched.first;
        if (market.isGlobal && deviceIso != 'UG') return matched.first;
      }
    }
    final tz = DateTime.now().timeZoneName.toUpperCase();
    if (tz.contains('QATAR') || tz.contains('AST')) return byIso('QA');
    if (tz.contains('EAT') || tz.contains('KAMPALA')) return byIso('UG');
    if (tz.contains('DUBAI') || tz.contains('GST')) return byIso('AE');
    return market.isGlobal ? byIso('QA') : byIso('UG');
  }

  static String formatFullPhone(String dialCode, String rawLocal) {
    var trimmed = rawLocal.trim().replaceAll(' ', '');
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('+')) return trimmed;
    if (trimmed.startsWith('0')) {
      trimmed = trimmed.substring(1);
    }
    return '$dialCode$trimmed';
  }
}

