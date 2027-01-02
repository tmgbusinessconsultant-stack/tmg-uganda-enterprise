import '../../features/platform_v2/services/tmg_platform_v2_service.dart';
import '../../services/monitoring/app_telemetry_service.dart';

import 'package:intl/intl.dart';

import '../config/market_config.dart';

class FxRateProvenance {
  final String source;
  final DateTime effectiveAtUtc;
  final int rateVersion;
  final bool isFallback;

  FxRateProvenance({
    required this.source,
    DateTime? effectiveAtUtc,
    this.rateVersion = 1,
    this.isFallback = false,
  }) : effectiveAtUtc = (effectiveAtUtc ?? DateTime.now().toUtc()).toUtc();

  bool get isStale =>
      !isFallback &&
      DateTime.now().toUtc().difference(effectiveAtUtc).inHours >= 24;

  Map<String, dynamic> toJson() => {
    'source': source,
    'effectiveAtUtc': effectiveAtUtc.toIso8601String(),
    'rateVersion': rateVersion,
    'isFallback': isFallback,
  };

  factory FxRateProvenance.fromJson(Map<String, dynamic> json) {
    return FxRateProvenance(
      source: (json['source'] ?? 'canonical_baseline_v1').toString(),
      effectiveAtUtc: json['effectiveAtUtc'] != null
          ? DateTime.tryParse(json['effectiveAtUtc'].toString())?.toUtc()
          : null,
      rateVersion: (json['rateVersion'] as num?)?.toInt() ?? 1,
      isFallback: (json['isFallback'] as bool?) ?? false,
    );
  }
}

class FxConversionResult {
  final MoneyAmount original;
  final MoneyAmount converted;
  final double effectiveRate;
  final FxRateProvenance provenance;

  const FxConversionResult({
    required this.original,
    required this.converted,
    required this.effectiveRate,
    required this.provenance,
  });
}

class MoneyAmount {
  final double amount;
  final String currencyCode;

  MoneyAmount({required double amount, required String currencyCode})
    : currencyCode = currencyCode.trim().isEmpty
          ? 'USD'
          : currencyCode.trim().toUpperCase(),
      amount = _normalizeAmount(amount, currencyCode);

  static int decimalPlacesFor(String code) {
    return CurrencyService.byCode(code).zeroDecimals ? 0 : 2;
  }

  static double _normalizeAmount(double raw, String code) {
    if (raw.isNaN || raw.isInfinite) return 0.0;
    final decimals = decimalPlacesFor(code);
    if (decimals == 0) return raw.roundToDouble();
    return (raw * 100).roundToDouble() / 100.0;
  }

  int get decimalPlaces => decimalPlacesFor(currencyCode);

  int get minorUnits {
    if (decimalPlaces == 0) return amount.round();
    return (amount * 100).round();
  }

  String get formatted => CurrencyService.format(amount, currencyCode);

  FxConversionResult convertTo(String targetCurrency) {
    return CurrencyService.convertWithProvenance(this, targetCurrency);
  }

  Map<String, dynamic> toJson() => {
    'amount': amount,
    'currencyCode': currencyCode,
    'decimalPlaces': decimalPlaces,
    'minorUnits': minorUnits,
  };

  factory MoneyAmount.fromJson(Map<String, dynamic> json) {
    return MoneyAmount(
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currencyCode: (json['currencyCode'] ?? 'USD').toString(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MoneyAmount &&
      other.currencyCode == currencyCode &&
      other.minorUnits == minorUnits;

  @override
  int get hashCode => Object.hash(currencyCode, minorUnits);

  @override
  String toString() => formatted;
}

class CurrencyOption {
  final String code;
  final String symbol;
  final String name;
  final bool zeroDecimals;

  const CurrencyOption({
    required this.code,
    required this.symbol,
    required this.name,
    this.zeroDecimals = false,
  });

  String get dropdownLabel => '$code - $name';
}

class CurrencyService {
  static String activeCompanyCurrencyCode = 'USD';
  static String get currencyCode => activeCompanyCurrencyCode;
  static String get currencySymbol => byCode(activeCompanyCurrencyCode).symbol;

  static void setActiveCompanyCurrency(String code) {
    final clean = code.trim().toUpperCase();
    if (clean.isNotEmpty) {
      activeCompanyCurrencyCode = clean;
    }
  }

  static const List<CurrencyOption> allCurrencies = [
    CurrencyOption(code: 'USD', symbol: 'USD', name: 'US Dollar'),
    CurrencyOption(
      code: 'UGX',
      symbol: 'UGX',
      name: 'Uganda Shilling',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'EUR', symbol: 'EUR', name: 'Euro'),
    CurrencyOption(code: 'GBP', symbol: 'GBP', name: 'British Pound'),
    CurrencyOption(code: 'QAR', symbol: 'QAR', name: 'Qatari Riyal'),
    CurrencyOption(code: 'AED', symbol: 'AED', name: 'UAE Dirham'),
    CurrencyOption(code: 'SAR', symbol: 'SAR', name: 'Saudi Riyal'),
    CurrencyOption(
      code: 'KES',
      symbol: 'KES',
      name: 'Kenyan Shilling',
      zeroDecimals: true,
    ),
    CurrencyOption(
      code: 'TZS',
      symbol: 'TZS',
      name: 'Tanzanian Shilling',
      zeroDecimals: true,
    ),
    CurrencyOption(
      code: 'RWF',
      symbol: 'RWF',
      name: 'Rwandan Franc',
      zeroDecimals: true,
    ),
    CurrencyOption(
      code: 'SSP',
      symbol: 'SSP',
      name: 'South Sudanese Pound',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'ZAR', symbol: 'ZAR', name: 'South African Rand'),
    CurrencyOption(code: 'NGN', symbol: 'NGN', name: 'Nigerian Naira'),
    CurrencyOption(code: 'INR', symbol: 'INR', name: 'Indian Rupee'),
    CurrencyOption(code: 'CAD', symbol: 'CAD', name: 'Canadian Dollar'),
    CurrencyOption(code: 'AUD', symbol: 'AUD', name: 'Australian Dollar'),
    CurrencyOption(
      code: 'JPY',
      symbol: 'JPY',
      name: 'Japanese Yen',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'CNY', symbol: 'CNY', name: 'Chinese Yuan'),
    CurrencyOption(
      code: 'KRW',
      symbol: 'KRW',
      name: 'South Korean Won',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'HKD', symbol: 'HKD', name: 'Hong Kong Dollar'),
    CurrencyOption(code: 'SGD', symbol: 'SGD', name: 'Singapore Dollar'),
    CurrencyOption(code: 'MYR', symbol: 'MYR', name: 'Malaysian Ringgit'),
    CurrencyOption(
      code: 'IDR',
      symbol: 'IDR',
      name: 'Indonesian Rupiah',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'PHP', symbol: 'PHP', name: 'Philippine Peso'),
    CurrencyOption(
      code: 'VND',
      symbol: 'VND',
      name: 'Vietnamese Dong',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'THB', symbol: 'THB', name: 'Thai Baht'),
    CurrencyOption(code: 'PKR', symbol: 'PKR', name: 'Pakistani Rupee'),
    CurrencyOption(code: 'BDT', symbol: 'BDT', name: 'Bangladeshi Taka'),
    CurrencyOption(code: 'LKR', symbol: 'LKR', name: 'Sri Lankan Rupee'),
    CurrencyOption(code: 'NPR', symbol: 'NPR', name: 'Nepalese Rupee'),
    CurrencyOption(code: 'KWD', symbol: 'KWD', name: 'Kuwaiti Dinar'),
    CurrencyOption(code: 'BHD', symbol: 'BHD', name: 'Bahraini Dinar'),
    CurrencyOption(code: 'OMR', symbol: 'OMR', name: 'Omani Rial'),
    CurrencyOption(code: 'JOD', symbol: 'JOD', name: 'Jordanian Dinar'),
    CurrencyOption(code: 'ILS', symbol: 'ILS', name: 'Israeli Shekel'),
    CurrencyOption(code: 'EGP', symbol: 'EGP', name: 'Egyptian Pound'),
    CurrencyOption(code: 'MAD', symbol: 'MAD', name: 'Moroccan Dirham'),
    CurrencyOption(code: 'GHS', symbol: 'GHS', name: 'Ghanaian Cedi'),
    CurrencyOption(code: 'ETB', symbol: 'ETB', name: 'Ethiopian Birr'),
    CurrencyOption(
      code: 'XOF',
      symbol: 'XOF',
      name: 'West African CFA Franc',
      zeroDecimals: true,
    ),
    CurrencyOption(
      code: 'XAF',
      symbol: 'XAF',
      name: 'Central African CFA Franc',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'ZMW', symbol: 'ZMW', name: 'Zambian Kwacha'),
    CurrencyOption(code: 'MZN', symbol: 'MZN', name: 'Mozambican Metical'),
    CurrencyOption(code: 'AOA', symbol: 'AOA', name: 'Angolan Kwanza'),
    CurrencyOption(code: 'CHF', symbol: 'CHF', name: 'Swiss Franc'),
    CurrencyOption(code: 'SEK', symbol: 'SEK', name: 'Swedish Krona'),
    CurrencyOption(code: 'NOK', symbol: 'NOK', name: 'Norwegian Krone'),
    CurrencyOption(code: 'DKK', symbol: 'DKK', name: 'Danish Krone'),
    CurrencyOption(code: 'PLN', symbol: 'PLN', name: 'Polish Zloty'),
    CurrencyOption(code: 'CZK', symbol: 'CZK', name: 'Czech Koruna'),
    CurrencyOption(
      code: 'HUF',
      symbol: 'HUF',
      name: 'Hungarian Forint',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'RON', symbol: 'RON', name: 'Romanian Leu'),
    CurrencyOption(code: 'TRY', symbol: 'TRY', name: 'Turkish Lira'),
    CurrencyOption(code: 'UAH', symbol: 'UAH', name: 'Ukrainian Hryvnia'),
    CurrencyOption(code: 'NZD', symbol: 'NZD', name: 'New Zealand Dollar'),
    CurrencyOption(code: 'MXN', symbol: 'MXN', name: 'Mexican Peso'),
    CurrencyOption(code: 'BRL', symbol: 'BRL', name: 'Brazilian Real'),
    CurrencyOption(code: 'ARS', symbol: 'ARS', name: 'Argentine Peso'),
    CurrencyOption(code: 'COP', symbol: 'COP', name: 'Colombian Peso'),
    CurrencyOption(
      code: 'CLP',
      symbol: 'CLP',
      name: 'Chilean Peso',
      zeroDecimals: true,
    ),
    CurrencyOption(code: 'PEN', symbol: 'PEN', name: 'Peruvian Sol'),
  ];

  static CurrencyOption byCode(String code) {
    final clean = code.trim().toUpperCase();
    return allCurrencies.firstWhere(
      (c) => c.code == clean,
      orElse: () => CurrencyOption(code: clean, symbol: clean, name: clean),
    );
  }

  static String format(double amount, [String? currencyCode]) {
    final effectiveCode = (currencyCode == null || currencyCode.trim().isEmpty)
        ? activeCompanyCurrencyCode
        : currencyCode;
    final clean = effectiveCode.trim().toUpperCase();
    final opt = allCurrencies.where((c) => c.code == clean);
    if (opt.isNotEmpty && opt.first.zeroDecimals) {
      final fmt = NumberFormat('#,##0', 'en_US');
      return '${fmt.format(amount)} $clean';
    }
    const threeDecimal = {'KWD', 'BHD', 'OMR', 'JOD', 'LYD', 'TND', 'IQD'};
    if (threeDecimal.contains(clean)) {
      final fmt = NumberFormat('#,##0.000', 'en_US');
      return '$clean ${fmt.format(amount)}';
    }
    final hasCents = (amount - amount.roundToDouble()).abs() >= 0.005;
    final fmt = NumberFormat(hasCents ? '#,##0.00' : '#,##0', 'en_US');
    final displayCode = clean.isEmpty ? 'USD' : clean;
    return '$displayCode ${fmt.format(amount)}';
  }

  static final Map<String, double> _usdRates = {
    'USD': 1.0,
    'UGX': 3700.0,
    'QAR': 3.64,
    'AED': 3.67,
    'SAR': 3.75,
    'EUR': 0.92,
    'GBP': 0.79,
    'KES': 129.0,
    'TZS': 2650.0,
    'RWF': 1360.0,
    'SSP': 3200.0,
    'ZAR': 18.2,
    'NGN': 1550.0,
    'INR': 84.0,
    'CAD': 1.39,
    'AUD': 1.53,
    'JPY': 155.0,
    'CNY': 7.2,
    'KRW': 1370.0,
    'HKD': 7.8,
    'SGD': 1.34,
    'MYR': 4.7,
    'IDR': 16200.0,
    'PHP': 58.0,
    'VND': 25400.0,
    'THB': 36.0,
    'PKR': 278.0,
    'BDT': 120.0,
    'LKR': 300.0,
    'NPR': 133.0,
    'KWD': 0.31,
    'BHD': 0.376,
    'OMR': 0.385,
    'JOD': 0.709,
    'ILS': 3.7,
    'EGP': 48.0,
    'MAD': 10.0,
    'GHS': 15.0,
    'ETB': 120.0,
    'XOF': 605.0,
    'XAF': 605.0,
    'ZMW': 25.0,
    'MZN': 64.0,
    'AOA': 920.0,
    'CHF': 0.88,
    'SEK': 10.5,
    'NOK': 10.7,
    'DKK': 6.9,
    'PLN': 4.0,
    'CZK': 23.0,
    'HUF': 360.0,
    'RON': 4.6,
    'TRY': 34.0,
    'RUB': 90.0,
    'UAH': 41.0,
    'NZD': 1.67,
    'MXN': 17.0,
    'BRL': 5.1,
    'ARS': 1000.0,
    'COP': 4200.0,
    'CLP': 940.0,
    'PEN': 3.75,
  };

  static double convert(double amount, String fromCurrency, String toCurrency) {
    return AppTelemetryService.traceSync('currency_convert', () {
      final f = fromCurrency.trim().toUpperCase();
      final t = toCurrency.trim().toUpperCase();
      if (f == t) return amount;
      final fromRate = f == 'USD' ? 1.0 : (_usdRates[f] ?? 1.0);
      final toRate = t == 'USD' ? 1.0 : (_usdRates[t] ?? 1.0);
      final usd = fromRate == 0 ? amount : (amount / fromRate);
      return usd * toRate;
    });
  }

  static FxRateProvenance _fxProvenance = FxRateProvenance(
    source: 'canonical_baseline_v1',
    effectiveAtUtc: DateTime.utc(2026, 1, 1),
    rateVersion: 1,
    isFallback: true,
  );

  static FxRateProvenance get fxProvenance => _fxProvenance;

  static Map<String, double> get currentRates =>
      Map<String, double>.unmodifiable(_usdRates);

  static void applyDynamicRates(
    Map<String, double> overrides, {
    String source = 'dynamic_fx_feed',
    DateTime? effectiveAtUtc,
  }) {
    var updated = false;
    overrides.forEach((code, rate) {
      if (rate > 0) {
        _usdRates[code.trim().toUpperCase()] = rate;
        updated = true;
      }
    });
    if (updated) {
      _fxProvenance = FxRateProvenance(
        source: source.trim().isEmpty ? 'dynamic_fx_feed' : source.trim(),
        effectiveAtUtc: (effectiveAtUtc ?? DateTime.now().toUtc()).toUtc(),
        rateVersion: _fxProvenance.rateVersion + 1,
        isFallback: false,
      );
    }
  }

  static FxConversionResult convertWithProvenance(
    MoneyAmount money,
    String targetCurrency,
  ) {
    final target = targetCurrency.trim().isEmpty
        ? money.currencyCode
        : targetCurrency.trim().toUpperCase();
    if (money.currencyCode == target) {
      return FxConversionResult(
        original: money,
        converted: money,
        effectiveRate: 1.0,
        provenance: _fxProvenance,
      );
    }
    final fromRate = money.currencyCode == 'USD'
        ? 1.0
        : (_usdRates[money.currencyCode] ?? 1.0);
    final toRate = target == 'USD' ? 1.0 : (_usdRates[target] ?? 1.0);
    final effectiveRate = fromRate == 0 ? 1.0 : (toRate / fromRate);
    final convertedValue = convert(money.amount, money.currencyCode, target);
    return FxConversionResult(
      original: money,
      converted: MoneyAmount(amount: convertedValue, currencyCode: target),
      effectiveRate: effectiveRate,
      provenance: _fxProvenance,
    );
  }

  static const Map<String, Map<String, double>> _canonicalPlanPrices = {
    'starter': {'USD': 9, 'QAR': 33, 'AED': 33, 'SAR': 34, 'UGX': 20000},
    'personal': {'USD': 9, 'QAR': 33, 'AED': 33, 'SAR': 34, 'UGX': 20000},
    'business': {'USD': 19, 'QAR': 69, 'AED': 70, 'SAR': 71, 'UGX': 50000},
    'enterprise': {
      'USD': 49,
      'QAR': 179,
      'AED': 180,
      'SAR': 184,
      'UGX': 180000,
    },
  };

  static double planFeeForCurrency(String planKey, String currencyCode) {
    final code = currencyCode.trim().toUpperCase();
    final key = planKey.trim().toLowerCase();
    if (key == 'free' || key == 'personal_free') return 0;
    final normalizedTier = _canonicalPlanPrices.containsKey(key)
        ? key
        : (key.contains('enterprise')
              ? 'enterprise'
              : (key.contains('business') || key.contains('growth')
                    ? 'business'
                    : 'starter'));
    final plan = TmgPlatformV2Service.instance.planById(normalizedTier);
    final defaultUsd = _canonicalPlanPrices[normalizedTier]?['USD'] ?? 19;
    final usdBase = plan.monthlyUsd > 0 ? plan.monthlyUsd : defaultUsd;
    if (code == 'USD') return usdBase;
    if (usdBase == defaultUsd) {
      final direct = _canonicalPlanPrices[normalizedTier]?[code];
      if (direct != null) return direct;
    }
    final rate = _usdRates[code] ?? 1.0;
    return (usdBase * rate).roundToDouble();
  }

  static String activationLabelForPlan({
    required String planKey,
    required String currencyCode,
    required bool isPaidNow,
  }) {
    if (!isPaidNow) {
      return 'Free Trial (${format(0, currencyCode)})';
    }
    final fee = planFeeForCurrency(planKey, currencyCode);
    return 'Pay Now (${format(fee, currencyCode)})';
  }

  static String planPriceForCurrency(String planKey, String currencyCode) {
    final code = currencyCode.trim().toUpperCase();
    final key = planKey.trim().toLowerCase();
    final fee = planFeeForCurrency(key, code);
    final formatted = format(fee, code);
    switch (key) {
      case 'free':
        return 'Free Plan - $formatted/mo (1 Business, 100 Products)';
      case 'starter':
      case 'personal':
        return 'Starter Plan - $formatted/mo';
      case 'business':
        return 'Business Plan - $formatted/mo';
      default:
        return 'Enterprise Plan - $formatted+/mo';
    }
  }

  static String pricingLabel({
    required MarketConfig market,
    required String plan,
  }) {
    switch (plan.trim().toLowerCase()) {
      case 'free':
        return market.isGlobal ? 'USD 0' : '0 UGX';
      case 'starter':
      case 'personal':
        return market.isGlobal ? '\$9' : '20,000 UGX';
      case 'business':
        return market.isGlobal ? '\$19' : '50,000 UGX';
      case 'enterprise':
        return market.isGlobal ? '\$49+' : '150,000+ UGX';
      default:
        return market.isGlobal ? 'USD 0' : '0 UGX';
    }
  }
}
