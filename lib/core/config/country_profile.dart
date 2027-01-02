import '../utils/country_dial_service.dart';

/// Single source of truth for country behaviour. Region is data, not code.
/// Every country has identical structure; Uganda and Qatar are just rows.
class CountryProfile {
  final CountryDialInfo dial;
  final String timezone; // IANA, e.g. Asia/Qatar
  final String language; // ISO 639-1 default
  final List<String> paymentRails;
  final String taxLabel;
  final bool rtl;

  const CountryProfile({
    required this.dial,
    required this.timezone,
    required this.language,
    required this.paymentRails,
    required this.taxLabel,
    this.rtl = false,
  });

  String get iso => dial.isoCode;
  String get name => dial.name;
  String get currencyCode => dial.currencyCode;
  String get dialCode => dial.dialCode;
}

class CountryRegistry {
  // Overrides only where country differs from global defaults.
  static const _o =
      <
        String,
        ({String tz, String lang, List<String> rails, String tax, bool rtl})
      >{
        'QA': (
          tz: 'Asia/Qatar',
          lang: 'ar',
          rails: ['NAPS / Card POS', 'Bank Transfer', 'Payment Link', 'Cash'],
          tax: 'CR Number',
          rtl: true,
        ),
        'AE': (
          tz: 'Asia/Dubai',
          lang: 'ar',
          rails: ['Card POS', 'Bank Transfer', 'Payment Link', 'Cash'],
          tax: 'VAT / TRN',
          rtl: true,
        ),
        'SA': (
          tz: 'Asia/Riyadh',
          lang: 'ar',
          rails: ['Mada', 'Bank Transfer', 'Payment Link', 'Cash'],
          tax: 'VAT / ZATCA',
          rtl: true,
        ),
        'UG': (
          tz: 'Africa/Kampala',
          lang: 'en',
          rails: ['MTN MoMo', 'Airtel Money', 'Bank', 'Cash'],
          tax: 'TIN / EFRIS',
          rtl: false,
        ),
        'KE': (
          tz: 'Africa/Nairobi',
          lang: 'sw',
          rails: ['M-Pesa', 'Bank', 'Card', 'Cash'],
          tax: 'PIN / eTIMS',
          rtl: false,
        ),
        'TZ': (
          tz: 'Africa/Dar_es_Salaam',
          lang: 'sw',
          rails: ['M-Pesa', 'Tigo Pesa', 'Bank', 'Cash'],
          tax: 'TIN / TRA',
          rtl: false,
        ),
        'RW': (
          tz: 'Africa/Kigali',
          lang: 'en',
          rails: ['MTN MoMo', 'Airtel Money', 'Bank', 'Cash'],
          tax: 'TIN / EBM',
          rtl: false,
        ),
        'NG': (
          tz: 'Africa/Lagos',
          lang: 'en',
          rails: ['Bank Transfer', 'Card POS', 'Cash'],
          tax: 'TIN / VAT',
          rtl: false,
        ),
        'ZA': (
          tz: 'Africa/Johannesburg',
          lang: 'en',
          rails: ['Card POS', 'EFT', 'Cash'],
          tax: 'VAT',
          rtl: false,
        ),
        'IN': (
          tz: 'Asia/Kolkata',
          lang: 'en',
          rails: ['UPI', 'Card', 'Bank', 'Cash'],
          tax: 'GST / GSTIN',
          rtl: false,
        ),
        'PK': (
          tz: 'Asia/Karachi',
          lang: 'ur',
          rails: ['JazzCash', 'EasyPaisa', 'Bank', 'Cash'],
          tax: 'NTN / GST',
          rtl: true,
        ),
        'GB': (
          tz: 'Europe/London',
          lang: 'en',
          rails: ['Card', 'Bank Transfer', 'Cash'],
          tax: 'VAT',
          rtl: false,
        ),
        'US': (
          tz: 'America/New_York',
          lang: 'en',
          rails: ['Card', 'ACH', 'Cash'],
          tax: 'EIN / Sales Tax',
          rtl: false,
        ),
      };

  static CountryProfile byIso(String iso) {
    final dial = CountryDialService.byIso(iso.trim().toUpperCase());
    final o = _o[dial.isoCode];
    return CountryProfile(
      dial: dial,
      timezone: o?.tz ?? 'UTC',
      language: o?.lang ?? 'en',
      paymentRails: o?.rails ?? const ['Card', 'Bank Transfer', 'Cash'],
      taxLabel: o?.tax ?? 'Tax ID / VAT',
      rtl: o?.rtl ?? false,
    );
  }

  static List<CountryProfile> get all =>
      CountryDialService.sortedCountries.map((c) => byIso(c.isoCode)).toList();
}
