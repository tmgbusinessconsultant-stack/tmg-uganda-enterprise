import 'dart:ui' as ui;
import '../config/market_config.dart';

class CountryDialInfo {
  final String isoCode;
  final String name;
  final String dialCode;
  final String currencyCode;
  final String sampleLocalNumber;
  final int minDigits;
  final int maxDigits;
  final List<String> allowedStarts;

  const CountryDialInfo({
    required this.isoCode,
    required this.name,
    required this.dialCode,
    required this.currencyCode,
    required this.sampleLocalNumber,
    this.minDigits = 7,
    this.maxDigits = 14,
    this.allowedStarts = const [],
  });

  String get dropdownLabel => '$dialCode ($isoCode)';
}

class CountryDialService {
  static const List<CountryDialInfo> countries = [
    CountryDialInfo(isoCode: 'QA', name: 'Qatar', dialCode: '+974', currencyCode: 'QAR', sampleLocalNumber: '70454450', minDigits: 8, maxDigits: 8, allowedStarts: ['3', '5', '6', '7']),
    CountryDialInfo(isoCode: 'UG', name: 'Uganda', dialCode: '+256', currencyCode: 'UGX', sampleLocalNumber: '772123456', minDigits: 9, maxDigits: 9, allowedStarts: ['7', '3', '4']),
    CountryDialInfo(isoCode: 'KE', name: 'Kenya', dialCode: '+254', currencyCode: 'KES', sampleLocalNumber: '712345678', minDigits: 9, maxDigits: 9, allowedStarts: ['7', '1']),
    CountryDialInfo(isoCode: 'TZ', name: 'Tanzania', dialCode: '+255', currencyCode: 'TZS', sampleLocalNumber: '712345678', minDigits: 9, maxDigits: 9, allowedStarts: ['6', '7']),
    CountryDialInfo(isoCode: 'SS', name: 'South Sudan', dialCode: '+211', currencyCode: 'SSP', sampleLocalNumber: '921234567'),
    CountryDialInfo(isoCode: 'RW', name: 'Rwanda', dialCode: '+250', currencyCode: 'RWF', sampleLocalNumber: '788123456', minDigits: 9, maxDigits: 9, allowedStarts: ['7']),
    CountryDialInfo(isoCode: 'AE', name: 'UAE', dialCode: '+971', currencyCode: 'AED', sampleLocalNumber: '501234567', minDigits: 9, maxDigits: 9, allowedStarts: ['5']),
    CountryDialInfo(isoCode: 'SA', name: 'Saudi Arabia', dialCode: '+966', currencyCode: 'SAR', sampleLocalNumber: '501234567', minDigits: 9, maxDigits: 9, allowedStarts: ['5']),
    CountryDialInfo(isoCode: 'GB', name: 'United Kingdom', dialCode: '+44', currencyCode: 'GBP', sampleLocalNumber: '7700900123', minDigits: 10, maxDigits: 10, allowedStarts: ['7', '1', '2', '3']),
    CountryDialInfo(isoCode: 'US', name: 'United States / Canada', dialCode: '+1', currencyCode: 'USD', sampleLocalNumber: '2025550143', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'DE', name: 'Germany / EU', dialCode: '+49', currencyCode: 'EUR', sampleLocalNumber: '15123456789', minDigits: 10, maxDigits: 12),
    CountryDialInfo(isoCode: 'FR', name: 'France / EU', dialCode: '+33', currencyCode: 'EUR', sampleLocalNumber: '612345678', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'ZA', name: 'South Africa', dialCode: '+27', currencyCode: 'ZAR', sampleLocalNumber: '821234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'NG', name: 'Nigeria', dialCode: '+234', currencyCode: 'NGN', sampleLocalNumber: '8021234567', minDigits: 10, maxDigits: 10, allowedStarts: ['7', '8', '9']),
    CountryDialInfo(isoCode: 'GH', name: 'Ghana', dialCode: '+233', currencyCode: 'USD', sampleLocalNumber: '241234567', minDigits: 9, maxDigits: 9),
    CountryDialInfo(isoCode: 'EG', name: 'Egypt', dialCode: '+20', currencyCode: 'USD', sampleLocalNumber: '1001234567', minDigits: 10, maxDigits: 10, allowedStarts: ['1']),
    CountryDialInfo(isoCode: 'ET', name: 'Ethiopia', dialCode: '+251', currencyCode: 'USD', sampleLocalNumber: '911234567', minDigits: 9, maxDigits: 9, allowedStarts: ['9', '7']),
    CountryDialInfo(isoCode: 'IN', name: 'India', dialCode: '+91', currencyCode: 'INR', sampleLocalNumber: '9876543210', minDigits: 10, maxDigits: 10, allowedStarts: ['6', '7', '8', '9']),
    CountryDialInfo(isoCode: 'AU', name: 'Australia', dialCode: '+61', currencyCode: 'AUD', sampleLocalNumber: '412345678', minDigits: 9, maxDigits: 9, allowedStarts: ['4']),
    CountryDialInfo(isoCode: 'JP', name: 'Japan', dialCode: '+81', currencyCode: 'USD', sampleLocalNumber: '9012345678', minDigits: 10, maxDigits: 10),
    CountryDialInfo(isoCode: 'CN', name: 'China', dialCode: '+86', currencyCode: 'USD', sampleLocalNumber: '13800138000', minDigits: 11, maxDigits: 11, allowedStarts: ['1']),
  ];

  static CountryDialInfo fromMarket(TmgMarket market, {String? preferredCurrency}) {
    if (preferredCurrency != null && preferredCurrency.trim().isNotEmpty) {
      return byCurrency(preferredCurrency);
    }
    return market == TmgMarket.uganda ? byIso('UG') : byIso('US');
  }

  static CountryDialInfo byIso(String isoCode) {
    final clean = isoCode.trim().toUpperCase();
    return countries.firstWhere((c) => c.isoCode == clean, orElse: () => countries.first);
  }

  static CountryDialInfo byDialCode(String dialCode) {
    final clean = dialCode.trim();
    return countries.firstWhere((c) => c.dialCode == clean, orElse: () => countries.first);
  }

  static CountryDialInfo byCurrency(String currencyCode) {
    final clean = currencyCode.trim().toUpperCase();
    if (clean == 'USD') return byIso('US');
    return countries.firstWhere((c) => c.currencyCode == clean, orElse: () => countries.first);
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
    var trimmed = rawLocal.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('+')) return trimmed;
    if (trimmed.startsWith('0')) {
      trimmed = trimmed.substring(1);
    }
    return '$dialCode$trimmed';
  }

  static String? validatePhone(String fullOrLocalPhone, {String? dialCodeHint}) {
    final raw = fullOrLocalPhone.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (raw.isEmpty) return 'Phone number is required.';
    CountryDialInfo country = dialCodeHint != null ? byDialCode(dialCodeHint) : countries.first;
    String localDigits = raw;
    if (raw.startsWith('+')) {
      CountryDialInfo? matched;
      for (final c in countries) {
        if (raw.startsWith(c.dialCode) && (matched == null || c.dialCode.length > matched.dialCode.length)) {
          matched = c;
        }
      }
      if (matched == null) {
        return 'Unsupported country dial code. Select a valid code from the dropdown.';
      }
      country = matched;
      localDigits = raw.substring(matched.dialCode.length);
    }
    if (localDigits.startsWith('0') && localDigits.length > 1) {
      localDigits = localDigits.substring(1);
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(localDigits)) {
      return 'Phone number must contain digits only.';
    }
    if (localDigits.length < country.minDigits || localDigits.length > country.maxDigits) {
      final reqLen = country.minDigits == country.maxDigits
          ? '${country.minDigits} digits'
          : '${country.minDigits}-${country.maxDigits} digits';
      return 'Invalid ${country.name} (${country.dialCode}) number: enter $reqLen (e.g. ${country.sampleLocalNumber}).';
    }
    if (RegExp(r'^(\d)\1+$').hasMatch(localDigits)) {
      return 'Invalid phone number: repeated digits like $localDigits are not allowed.';
    }
    if ('0123456789012345'.contains(localDigits) || '9876543210987654'.contains(localDigits)) {
      return 'Invalid phone number: sequential test digits are not allowed.';
    }
    if (country.allowedStarts.isNotEmpty && !country.allowedStarts.any((p) => localDigits.startsWith(p))) {
      return 'Invalid ${country.name} (${country.dialCode}) mobile prefix (e.g. ${country.sampleLocalNumber}).';
    }
    return null;
  }
}



