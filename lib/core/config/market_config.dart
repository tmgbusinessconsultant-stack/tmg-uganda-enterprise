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

  String formatPrice(double amount) => CurrencyService.format(amount, currencyCode);
  // Auto price labels - follow company/market currencyCode, not hardcoded UGX/USD
  String get starterPriceLabel => '${formatPrice(_starterPriceFor(currencyCode))} / month';
  String get businessPriceLabel => '${formatPrice(_businessPriceFor(currencyCode))} / month';
  String get enterprisePriceLabel => '${formatPrice(_enterprisePriceFor(currencyCode))} / month';
  static double _starterPriceFor(String code) => switch (code) {
    'USD' => 9, 'QAR' => 33, 'AED' => 33, 'SAR' => 34, 'GBP' => 7, 'EUR' => 8,
    'KES' => 1200, 'TZS' => 24000, 'RWF' => 13000, 'SSP' => 12000, 'INR' => 750, _ => 20000, // UGX default
  };
  static double _businessPriceFor(String code) => switch (code) {
    'USD' => 19, 'QAR' => 69, 'AED' => 70, 'SAR' => 71, 'GBP' => 15, 'EUR' => 17,
    'KES' => 2500, 'TZS' => 50000, 'RWF' => 27000, 'SSP' => 25000, 'INR' => 1600, _ => 50000,
  };
  static double _enterprisePriceFor(String code) => switch (code) {
    'USD' => 49, 'QAR' => 179, 'AED' => 180, 'SAR' => 184, 'GBP' => 39, 'EUR' => 45,
    'KES' => 6500, 'TZS' => 130000, 'RWF' => 70000, 'SSP' => 65000, 'INR' => 4100, _ => 150000,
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
    heroSubheadline:
        'Manage sales, inventory, payroll, customer accounts, and business operations from one system. Built for East African businesses with offline-first technology and Mobile Money integration.',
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
    heroSubheadline:
        'Manage sales, operations, customers, payroll, and business intelligence from anywhere in the world. Cloud-enabled, AI-powered, and built for growing businesses.',
    trustBadges: [
      'Cloud + Offline Sync',
      'Works in 100+ Countries',
      'PayPal & Card Ready',
      'Cancel Anytime',
    ],
  );

  static MarketConfig forMarket(TmgMarket market) =>
      market == TmgMarket.uganda ? ugandaConfig : globalConfig;

  /// Detects initial route from browser URL path (/ug, /global, or / Main Gate).
  static TmgMarket? detectMarketFromUri(Uri uri) {
    final path = uri.path.toLowerCase();
    if (path == '/ug' || path.startsWith('/ug/')) return TmgMarket.uganda;
    if (path == '/global' || path.startsWith('/global/')) return TmgMarket.global;
    return null;
  }

  /// Detects Phase 3 ecosystem subpaths (/tools, /website-builder, /shop).
  static String? detectInitialSectionFromUri(Uri uri) {
    final path = uri.path.toLowerCase();
    if (path == '/tools' || path.startsWith('/tools/')) return 'tools';
    if (path == '/website-builder' || path.startsWith('/website-builder/')) return 'website-builder';
    if (path == '/shop' || path.startsWith('/shop/')) return 'shop';
    return null;
  }

  static String? get initialWebSection {
    if (!kIsWeb) return null;
    return detectInitialSectionFromUri(Uri.base);
  }

  /// Automatically detects East Africa (UGX) vs International/Global (USD) from device country & timezone.
  static TmgMarket detectMarketFromDeviceLocale() {
    final country = (ui.PlatformDispatcher.instance.locale.countryCode ?? '').toUpperCase();
    const eastAfricaCountries = {'UG', 'KE', 'TZ', 'RW', 'BI', 'SS'};
    if (eastAfricaCountries.contains(country)) return TmgMarket.uganda;
    if (country.isNotEmpty) return TmgMarket.global;

    final tz = DateTime.now().timeZoneName.toUpperCase();
    if (tz.contains('EAT') || tz.contains('KAMPALA') || tz.contains('NAIROBI')) {
      return TmgMarket.uganda;
    }
    return TmgMarket.global;
  }

  static TmgMarket? get initialWebMarket {
    if (!kIsWeb) return null;
    return detectMarketFromUri(Uri.base);
  }
}






