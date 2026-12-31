import 'dart:ui' as ui;

import 'country_profile.dart';

/// What the device tells us. Country and language are separate signals.
class DeviceContext {
  final CountryProfile country;
  final String languageCode;
  final String source; // timezone | locale | fallback
  const DeviceContext(this.country, this.languageCode, this.source);
}

class DeviceDetector {
  static const _supportedLangs = {'en', 'ar', 'sw', 'lg'};

  /// Pure resolver, unit-testable without a device.
  static DeviceContext resolve({
    required String timeZoneName,
    required int offsetMinutes,
    String? localeCountry,
    String? localeLanguage,
  }) {
    final tz = timeZoneName.toUpperCase();
    const tzMap = {
      'QATAR': 'QA',
      'ARABIAN': 'QA',
      'DUBAI': 'AE',
      'GULF': 'AE',
      'KAMPALA': 'UG',
      'NAIROBI': 'KE',
      'INDIA': 'IN',
      'KOLKATA': 'IN',
      'PAKISTAN': 'PK',
      'KARACHI': 'PK',
      'LAGOS': 'NG',
      'W. CENTRAL': 'NG',
      'JOHANNESBURG': 'ZA',
      'SAST': 'ZA',
    };
    String? iso;
    var source = 'timezone';
    for (final e in tzMap.entries) {
      if (tz.contains(e.key)) {
        iso = e.value;
        break;
      }
    }
    // Ambiguous zones (EAT, GMT+03) fall through to locale, never guess
    // Uganda vs Qatar from offset alone: both are +03.
    if (iso == null) {
      final lc = (localeCountry ?? '').trim().toUpperCase();
      if (lc.length == 2) {
        iso = lc;
        source = 'locale';
      }
    }
    if (iso == null) {
      iso = 'US';
      source = 'fallback';
    }
    final lang = (localeLanguage ?? '').trim().toLowerCase();
    return DeviceContext(
      CountryRegistry.byIso(iso),
      _supportedLangs.contains(lang) ? lang : 'en',
      source,
    );
  }

  static DeviceContext detect() {
    final locale = ui.PlatformDispatcher.instance.locale;
    return resolve(
      timeZoneName: DateTime.now().timeZoneName,
      offsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
      localeCountry: locale.countryCode,
      localeLanguage: locale.languageCode,
    );
  }
}
