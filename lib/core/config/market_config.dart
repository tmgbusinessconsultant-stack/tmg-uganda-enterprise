import '../utils/currency_service.dart';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

enum TmgMarket { uganda, global }

class MarketConfig {
  final TmgMarket market;
  final String routePrefix;
  final String brandTitle;
  final String regionLabel;
  final String currencyCode;
  final String paymentMethodsLabel;
  final String supportPhoneDisplay;
  final String whatsAppDigits;
  final String hqLocationLabel;
  final String heroHeadline;
  final String heroSubheadline;
  final List<String> trustBadges;

  const MarketConfig({
    required this.market,
    required this.routePrefix,
    required this.brandTitle,
    required this.regionLabel,
    required this.currencyCode,
    required this.paymentMethodsLabel,
    required this.supportPhoneDisplay,
    required this.whatsAppDigits,
    required this.hqLocationLabel,
    required this.heroHeadline,
    required this.heroSubheadline,
    required this.trustBadges,
  });

  bool get isUganda => market == TmgMarket.uganda;

  String get currencySymbol => currencyCode == 'USD' ? '\$' : currencyCode;

  factory MarketConfig.uganda() => ugandaConfig;
  factory MarketConfig.global() => globalConfig;

  String formatPrice(double amount) =>
      CurrencyService.format(amount, currencyCode);
  // Auto price labels - follow company/market currencyCode, not hardcoded UGX/USD
  String get starterPriceLabel =>
      '${formatPrice(_starterPriceFor(currencyCode))} / month';
  String get businessPriceLabel =>
      '${formatPrice(_businessPriceFor(currencyCode))} / month';
  String get enterprisePriceLabel =>
      '${formatPrice(_enterprisePriceFor(currencyCode))} / month';
  static double _starterPriceFor(String code) => switch (code) {
    'USD' => 9,
    'QAR' => 33,
    'AED' => 33,
    'SAR' => 34,
    'GBP' => 7,
    'EUR' => 8,
    'KES' => 1200,
    'TZS' => 24000,
    'RWF' => 13000,
    'SSP' => 12000,
    'INR' => 750,
    'UGX' => 20000,
    _ => 9,
  };
  static double _businessPriceFor(String code) => switch (code) {
    'USD' => 19,
    'QAR' => 69,
    'AED' => 70,
    'SAR' => 71,
    'GBP' => 15,
    'EUR' => 17,
    'KES' => 2500,
    'TZS' => 50000,
    'RWF' => 27000,
    'SSP' => 25000,
    'INR' => 1600,
    'UGX' => 50000,
    _ => 19,
  };
  static double _enterprisePriceFor(String code) => switch (code) {
    'USD' => 49,
    'QAR' => 179,
    'AED' => 180,
    'SAR' => 184,
    'GBP' => 39,
    'EUR' => 45,
    'KES' => 6500,
    'TZS' => 130000,
    'RWF' => 70000,
    'SSP' => 65000,
    'INR' => 4100,
    'UGX' => 150000,
    _ => 49,
  };
  String formatCurrency(double amount) => formatPrice(amount);
  bool get isGlobal => market == TmgMarket.global;

  static const MarketConfig ugandaConfig = MarketConfig(
    market: TmgMarket.uganda,
    routePrefix: '/ug',
    brandTitle: 'TMG Business Suite \u2014 Uganda',
    regionLabel: 'Uganda & East Africa',
    currencyCode: 'UGX',
    paymentMethodsLabel: 'MTN MoMo \u2022 Airtel Money \u2022 Cash \u2022 Bank',
    supportPhoneDisplay: '+256 762 491 484',
    whatsAppDigits: '256762491484',
    hqLocationLabel: 'Kampala, Uganda \u2022 East Africa',
    heroHeadline: 'Run Your Entire Business From One Platform',
    heroSubheadline: 'Manage sales, inventory, payroll, customer accounts, and business operations from one system. Built for East African businesses with offline-first technology and Mobile Money integration.',
    trustBadges: [
      'Works 100% Offline',
      'MTN MoMo & Airtel Money Ready',
      'No Laptop Needed',
      'Built for Kampala & East Africa',
    ],
  );

  static const MarketConfig globalConfig = MarketConfig(
    market: TmgMarket.global,
    routePrefix: '/global',
    brandTitle: 'TMG Business Suite \u2014 Global',
    regionLabel: 'International / Worldwide',
    currencyCode: 'USD',
    paymentMethodsLabel: 'PayPal \u2022 Visa / Mastercard \u2022 Bank Wire',
    supportPhoneDisplay: '+974 7045 4450',
    whatsAppDigits: '97470454450',
    hqLocationLabel: 'Doha, Qatar \u2022 Serving Worldwide',
    heroHeadline: 'Run Your Entire Business From One Platform',
    heroSubheadline: 'Manage sales, operations, customers, payroll, and business intelligence from anywhere in the world. Cloud-enabled, AI-powered, and built for growing businesses.',
    trustBadges: [
      'Cloud + Offline Sync',
      'Works in 100+ Countries',
      'PayPal & Card Ready',
      'Cancel Anytime',
    ],
  );

  static MarketConfig forMarket(TmgMarket market) =>
      market == TmgMarket.uganda ? ugandaConfig : globalConfig;

  static MarketConfig forCountry(
    String countryCode, {
    String? currencyCode,
    String? languageCode,
  }) {
    final profile = TenantMarketProfile.fromCountry(
      countryCode,
      currencyCode: currencyCode,
      languageCode: languageCode,
    );
    final isEa = const {
      'UG',
      'KE',
      'TZ',
      'RW',
      'BI',
      'SS',
    }.contains(profile.countryCode);
    final base = isEa ? ugandaConfig : globalConfig;
    return MarketConfig(
      market: base.market,
      routePrefix: isEa ? '/ug' : '/global',
      brandTitle: 'TMG Business Suite - ${profile.regionDisplayName}',
      regionLabel: profile.regionDisplayName,
      currencyCode: profile.currencyCode,
      paymentMethodsLabel: profile.paymentRails.join(' \u2022 '),
      supportPhoneDisplay: base.supportPhoneDisplay,
      whatsAppDigits: base.whatsAppDigits,
      hqLocationLabel: base.hqLocationLabel,
      heroHeadline: base.heroHeadline,
      heroSubheadline: base.heroSubheadline,
      trustBadges: base.trustBadges,
    );
  }

  /// Detects initial route from browser URL path (/ug, /global, or / Main Gate).
  static TmgMarket? detectMarketFromUri(Uri uri) {
    final path = uri.path.toLowerCase();
    if (path == '/ug' || path.startsWith('/ug/')) return TmgMarket.uganda;
    if (path == '/global' || path.startsWith('/global/')) {
      return TmgMarket.global;
    }
    return null;
  }

  /// Detects Phase 3 ecosystem subpaths (/tools, /website-builder, /shop).
  static String? detectInitialSectionFromUri(Uri uri) {
    final path = uri.path.toLowerCase();
    if (path == '/tools' || path.startsWith('/tools/')) return 'tools';
    if (path == '/website-builder' || path.startsWith('/website-builder/')) {
      return 'website-builder';
    }
    if (path == '/shop' ||
        path.startsWith('/shop/') ||
        path == '/store' ||
        path.startsWith('/store/') ||
        path == '/marketplace' ||
        path.startsWith('/marketplace/') ||
        path == '/app-store') {
      return 'marketplace';
    }
    if (path == '/pricing' || path.startsWith('/pricing/')) return 'pricing';
    if (path == '/partners' || path.startsWith('/partners/')) return 'partners';
    if (path == '/contact' || path.startsWith('/contact/')) return 'contact';
    return null;
  }

  static String? storeBusinessIdFromUri(Uri uri) {
    final seg = uri.pathSegments;
    if (seg.length >= 2 && seg.first == 'store' && seg[1].trim().isNotEmpty) {
      return Uri.decodeComponent(seg[1].trim());
    }
    return null;
  }

  static String? get initialStoreBusinessId {
    if (!kIsWeb) return null;
    return storeBusinessIdFromUri(Uri.base);
  }

  static String? get initialWebSection {
    if (!kIsWeb) return null;
    return detectInitialSectionFromUri(Uri.base);
  }

  /// Automatically detects East Africa (UGX) vs International/Global (USD) from device country & timezone.
  static TmgMarket detectMarketFromDeviceLocale() {
    final country = (ui.PlatformDispatcher.instance.locale.countryCode ?? '')
        .toUpperCase();
    const eastAfricaCountries = {'UG', 'KE', 'TZ', 'RW', 'BI', 'SS'};
    if (eastAfricaCountries.contains(country)) return TmgMarket.uganda;
    if (country.isNotEmpty) return TmgMarket.global;

    final tz = DateTime.now().timeZoneName.toUpperCase();
    if (tz.contains('EAT') ||
        tz.contains('KAMPALA') ||
        tz.contains('NAIROBI')) {
      return TmgMarket.uganda;
    }
    return TmgMarket.global;
  }

  static TmgMarket? get initialWebMarket {
    if (!kIsWeb) return null;
    return detectMarketFromUri(Uri.base);
  }
}

enum TmgMarketPackId { eastAfrica, gcc, india, global }

class RegionalMarketPack {
  final TmgMarketPackId id;
  final String title;
  final String defaultCurrency;
  final List<String> supportedCurrencies;
  final List<String> paymentRails;
  final String taxComplianceLabel;
  final List<String> messagingChannels;
  final bool supportsArabicRtl;

  const RegionalMarketPack({
    required this.id,
    required this.title,
    required this.defaultCurrency,
    required this.supportedCurrencies,
    required this.paymentRails,
    required this.taxComplianceLabel,
    required this.messagingChannels,
    this.supportsArabicRtl = false,
  });

  static const RegionalMarketPack eastAfricaPack = RegionalMarketPack(
    id: TmgMarketPackId.eastAfrica,
    title: 'East Africa Pack',
    defaultCurrency: 'UGX',
    supportedCurrencies: ['UGX', 'KES', 'TZS', 'RWF'],
    paymentRails: ['MTN MoMo', 'Airtel Money', 'M-Pesa', 'Bank', 'Cash'],
    taxComplianceLabel: 'TIN / EFRIS / eTIMS',
    messagingChannels: ['WhatsApp Business', 'SMS', 'Phone'],
  );

  static const RegionalMarketPack gccPack = RegionalMarketPack(
    id: TmgMarketPackId.gcc,
    title: 'GCC Pack',
    defaultCurrency: 'QAR',
    supportedCurrencies: ['QAR', 'SAR', 'AED', 'BHD', 'OMR', 'KWD'],
    paymentRails: [
      'Ooredoo Money',
      'Vodafone Cash',
      'NAPS / Card POS',
      'Bank Transfer',
      'Payment Link',
      'Cash',
    ],
    taxComplianceLabel: 'GCC VAT & CR Number',
    messagingChannels: ['WhatsApp Business', 'SMS', 'Bilingual EN/AR'],
    supportsArabicRtl: true,
  );

  static const RegionalMarketPack indiaPack = RegionalMarketPack(
    id: TmgMarketPackId.india,
    title: 'India Pack',
    defaultCurrency: 'INR',
    supportedCurrencies: ['INR'],
    paymentRails: ['UPI', 'NEFT/IMPS', 'Card', 'Cash'],
    taxComplianceLabel: 'GST / GSTIN (HSN/SAC)',
    messagingChannels: ['WhatsApp Business', 'DLT SMS'],
  );

  static const RegionalMarketPack globalPack = RegionalMarketPack(
    id: TmgMarketPackId.global,
    title: 'Global Pack',
    defaultCurrency: 'USD',
    supportedCurrencies: ['USD', 'EUR', 'GBP', 'CAD', 'AUD', 'SGD', 'MYR'],
    paymentRails: ['Stripe', 'PayPal', 'Card', 'Bank Wire'],
    taxComplianceLabel: 'Standard Tax / VAT Invoice',
    messagingChannels: ['WhatsApp Business', 'Email', 'SMS'],
  );

  static const List<RegionalMarketPack> allPacks = [
    eastAfricaPack,
    gccPack,
    indiaPack,
    globalPack,
  ];

  static RegionalMarketPack resolve({
    String? countryCode,
    String? currencyCode,
  }) {
    final cc = (countryCode ?? '').trim().toUpperCase();
    final curr = (currencyCode ?? '').trim().toUpperCase();
    if (cc == 'IN' || curr == 'INR') return indiaPack;
    if (['QA', 'AE', 'SA', 'BH', 'OM', 'KW'].contains(cc) ||
        ['QAR', 'AED', 'SAR', 'BHD', 'OMR', 'KWD'].contains(curr)) {
      return gccPack;
    }
    if (['UG', 'KE', 'TZ', 'RW', 'BI', 'SS'].contains(cc) ||
        ['UGX', 'KES', 'TZS', 'RWF'].contains(curr)) {
      return eastAfricaPack;
    }
    return globalPack;
  }
}

class CountryTimezoneRegistry {
  static const Map<String, String> _countryToIana = {
    'QA': 'Asia/Qatar',
    'UG': 'Africa/Kampala',
    'AE': 'Asia/Dubai',
    'SA': 'Asia/Riyadh',
    'BH': 'Asia/Bahrain',
    'OM': 'Asia/Muscat',
    'KW': 'Asia/Kuwait',
    'KE': 'Africa/Nairobi',
    'TZ': 'Africa/Dar_es_Salaam',
    'RW': 'Africa/Kigali',
    'SS': 'Africa/Juba',
    'BI': 'Africa/Bujumbura',
    'ZA': 'Africa/Johannesburg',
    'NG': 'Africa/Lagos',
    'GH': 'Africa/Accra',
    'EG': 'Africa/Cairo',
    'IN': 'Asia/Kolkata',
    'SG': 'Asia/Singapore',
    'MY': 'Asia/Kuala_Lumpur',
    'CN': 'Asia/Shanghai',
    'JP': 'Asia/Tokyo',
    'GB': 'Europe/London',
    'DE': 'Europe/Berlin',
    'FR': 'Europe/Paris',
    'ES': 'Europe/Madrid',
    'PT': 'Europe/Lisbon',
    'NL': 'Europe/Amsterdam',
    'CH': 'Europe/Zurich',
    'US': 'America/New_York',
    'CA': 'America/Toronto',
    'BR': 'America/Sao_Paulo',
    'AU': 'Australia/Sydney',
    'NZ': 'Pacific/Auckland',
  };

  static const Map<String, int> _ianaOffsetMinutes = {
    'UTC': 0,
    'Asia/Qatar': 180,
    'Africa/Kampala': 180,
    'Asia/Dubai': 240,
    'Asia/Riyadh': 180,
    'Asia/Bahrain': 180,
    'Asia/Muscat': 240,
    'Asia/Kuwait': 180,
    'Africa/Nairobi': 180,
    'Africa/Dar_es_Salaam': 180,
    'Africa/Kigali': 120,
    'Africa/Juba': 120,
    'Africa/Bujumbura': 120,
    'Africa/Johannesburg': 120,
    'Africa/Lagos': 60,
    'Africa/Accra': 0,
    'Africa/Cairo': 120,
    'Asia/Kolkata': 330,
    'Asia/Singapore': 480,
    'Asia/Kuala_Lumpur': 480,
    'Asia/Shanghai': 480,
    'Asia/Tokyo': 540,
    'Europe/London': 0,
    'Europe/Berlin': 60,
    'Europe/Paris': 60,
    'Europe/Madrid': 60,
    'Europe/Lisbon': 0,
    'Europe/Amsterdam': 60,
    'Europe/Zurich': 60,
    'America/New_York': -300,
    'America/Toronto': -300,
    'America/Sao_Paulo': -180,
    'Australia/Sydney': 600,
    'Pacific/Auckland': 720,
  };

  static String defaultTimezoneForCountry(String? countryCode) {
    final cc = (countryCode ?? '').trim().toUpperCase();
    return _countryToIana[cc] ?? 'UTC';
  }

  static String normalizeTimezoneId(
    String? rawTimezone, {
    String? fallbackCountryCode,
  }) {
    final clean = (rawTimezone ?? '').trim();
    if (clean.isNotEmpty && (clean == 'UTC' || clean.contains('/'))) {
      return clean;
    }
    return defaultTimezoneForCountry(fallbackCountryCode);
  }

  static int offsetMinutesForTimezone(String timezoneId) {
    return _ianaOffsetMinutes[timezoneId.trim()] ?? 0;
  }

  static String formatUtcInTimezone(DateTime utcTimestamp, String timezoneId) {
    final utc = utcTimestamp.toUtc();
    final tz = normalizeTimezoneId(timezoneId);
    final shifted = utc.add(Duration(minutes: offsetMinutesForTimezone(tz)));
    final y = shifted.year.toString().padLeft(4, '0');
    final m = shifted.month.toString().padLeft(2, '0');
    final d = shifted.day.toString().padLeft(2, '0');
    final hh = shifted.hour.toString().padLeft(2, '0');
    final mm = shifted.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm ($tz)';
  }
}

class TenantMarketProfile {
  final String marketId;
  final String countryCode;
  final String regionDisplayName;
  final String currencyCode;
  final String timezone;
  final String language;
  final List<String> paymentRails;
  final String taxComplianceLabel;
  final bool supportsArabicRtl;

  const TenantMarketProfile({
    required this.marketId,
    required this.countryCode,
    required this.regionDisplayName,
    required this.currencyCode,
    required this.timezone,
    required this.language,
    required this.paymentRails,
    required this.taxComplianceLabel,
    this.supportsArabicRtl = false,
  });

  static const Map<String, ({String name, String currency, String lang})>
  _countryDefaults = {
    'QA': (name: 'Qatar & GCC', currency: 'QAR', lang: 'ar'),
    'AE': (name: 'United Arab Emirates & GCC', currency: 'AED', lang: 'ar'),
    'SA': (name: 'Saudi Arabia & GCC', currency: 'SAR', lang: 'ar'),
    'BH': (name: 'Bahrain & GCC', currency: 'BHD', lang: 'ar'),
    'OM': (name: 'Oman & GCC', currency: 'OMR', lang: 'ar'),
    'KW': (name: 'Kuwait & GCC', currency: 'KWD', lang: 'ar'),
    'US': (name: 'United States & North America', currency: 'USD', lang: 'en'),
    'CA': (name: 'Canada & North America', currency: 'CAD', lang: 'en'),
    'GB': (name: 'United Kingdom', currency: 'GBP', lang: 'en'),
    'DE': (name: 'Germany & EU', currency: 'EUR', lang: 'de'),
    'FR': (name: 'France & EU', currency: 'EUR', lang: 'fr'),
    'ES': (name: 'Spain & EU', currency: 'EUR', lang: 'es'),
    'PT': (name: 'Portugal & Lusophone', currency: 'EUR', lang: 'pt'),
    'AU': (name: 'Australia & APAC', currency: 'AUD', lang: 'en'),
    'IN': (name: 'India & South Asia', currency: 'INR', lang: 'en'),
    'SG': (name: 'Singapore & ASEAN', currency: 'SGD', lang: 'en'),
    'MY': (name: 'Malaysia & ASEAN', currency: 'MYR', lang: 'en'),
    'UG': (name: 'Uganda & East Africa', currency: 'UGX', lang: 'en'),
    'KE': (name: 'Kenya & East Africa', currency: 'KES', lang: 'sw'),
    'TZ': (name: 'Tanzania & East Africa', currency: 'TZS', lang: 'sw'),
    'RW': (name: 'Rwanda & East Africa', currency: 'RWF', lang: 'en'),
    'SS': (name: 'South Sudan & East Africa', currency: 'SSP', lang: 'en'),
    'NG': (name: 'Nigeria & West Africa', currency: 'NGN', lang: 'en'),
    'ZA': (name: 'South Africa & SADC', currency: 'ZAR', lang: 'en'),
  };

  factory TenantMarketProfile.fromCountry(
    String rawCountryCode, {
    String? currencyCode,
    String? languageCode,
    String? timezoneId,
  }) {
    final cc = rawCountryCode.trim().isEmpty
        ? 'US'
        : rawCountryCode.trim().toUpperCase();
    final defaults =
        _countryDefaults[cc] ??
        (name: 'International ($cc)', currency: 'USD', lang: 'en');
    final resolvedCurrency = (currencyCode ?? '').trim().isNotEmpty
        ? currencyCode!.trim().toUpperCase()
        : defaults.currency;
    final resolvedLang = (languageCode ?? '').trim().isNotEmpty
        ? languageCode!.trim().toLowerCase()
        : defaults.lang;
    final resolvedTz = (timezoneId ?? '').trim().isNotEmpty
        ? CountryTimezoneRegistry.normalizeTimezoneId(
            timezoneId,
            fallbackCountryCode: cc,
          )
        : CountryTimezoneRegistry.defaultTimezoneForCountry(cc);
    final pack = RegionalMarketPack.resolve(
      countryCode: cc,
      currencyCode: resolvedCurrency,
    );

    return TenantMarketProfile(
      marketId: 'mkt_${cc.toLowerCase()}',
      countryCode: cc,
      regionDisplayName: defaults.name,
      currencyCode: resolvedCurrency,
      timezone: resolvedTz,
      language: resolvedLang,
      paymentRails: pack.paymentRails,
      taxComplianceLabel: pack.taxComplianceLabel,
      supportsArabicRtl: pack.supportsArabicRtl || resolvedLang == 'ar',
    );
  }
}
