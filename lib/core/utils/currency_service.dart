import '../../features/platform_v2/services/tmg_platform_v2_service.dart';
import '../../services/monitoring/app_telemetry_service.dart';
import 'package:intl/intl.dart';
import '../config/market_config.dart';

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
    CurrencyOption(code: 'UGX', symbol: 'UGX', name: 'Uganda Shilling', zeroDecimals: true),
    CurrencyOption(code: 'EUR', symbol: 'EUR', name: 'Euro'),
    CurrencyOption(code: 'GBP', symbol: 'GBP', name: 'British Pound'),
    CurrencyOption(code: 'QAR', symbol: 'QAR', name: 'Qatari Riyal'),
    CurrencyOption(code: 'AED', symbol: 'AED', name: 'UAE Dirham'),
    CurrencyOption(code: 'SAR', symbol: 'SAR', name: 'Saudi Riyal'),
    CurrencyOption(code: 'KES', symbol: 'KES', name: 'Kenyan Shilling', zeroDecimals: true),
    CurrencyOption(code: 'TZS', symbol: 'TZS', name: 'Tanzanian Shilling', zeroDecimals: true),
    CurrencyOption(code: 'RWF', symbol: 'RWF', name: 'Rwandan Franc', zeroDecimals: true),
    CurrencyOption(code: 'SSP', symbol: 'SSP', name: 'South Sudanese Pound', zeroDecimals: true),
    CurrencyOption(code: 'ZAR', symbol: 'ZAR', name: 'South African Rand'),
    CurrencyOption(code: 'NGN', symbol: 'NGN', name: 'Nigerian Naira'),
    CurrencyOption(code: 'INR', symbol: 'INR', name: 'Indian Rupee'),
    CurrencyOption(code: 'CAD', symbol: 'CAD', name: 'Canadian Dollar'),
    CurrencyOption(code: 'AUD', symbol: 'AUD', name: 'Australian Dollar'),
  ];

  static CurrencyOption byCode(String code) {
    final clean = code.trim().toUpperCase();
    return allCurrencies.firstWhere(
      (c) => c.code == clean,
      orElse: () => allCurrencies.first,
    );
  }

  static String format(double amount, [String? currencyCode]) {
    final effectiveCode = (currencyCode == null || currencyCode.trim().isEmpty) ? activeCompanyCurrencyCode : currencyCode;
    final clean = effectiveCode.trim().toUpperCase();
    final opt = allCurrencies.where((c) => c.code == clean);
    if (opt.isNotEmpty && opt.first.zeroDecimals) {
      final fmt = NumberFormat('#,##0', 'en_US');
      return '${fmt.format(amount)} $clean';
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
  };

  static double convert(double amount, String fromCurrency, String toCurrency) { return AppTelemetryService.traceSync('currency_convert', () { final f = fromCurrency.trim().toUpperCase(); final t = toCurrency.trim().toUpperCase(); if (f == t) return amount; final fromRate = f == 'USD' ? 1.0 : (_usdRates[f] ?? 1.0); final toRate = t == 'USD' ? 1.0 : (_usdRates[t] ?? 1.0); final usd = fromRate == 0 ? amount : (amount / fromRate); return usd * toRate; }); }

    static Map<String, double> get currentRates => Map<String, double>.unmodifiable(_usdRates);

  static void applyDynamicRates(Map<String, double> overrides) {
    overrides.forEach((code, rate) {
      if (rate > 0) {
        _usdRates[code.trim().toUpperCase()] = rate;
      }
    });
  }

  static double planFeeForCurrency(String planKey, String currencyCode) {
    final code = currencyCode.trim().toUpperCase();
    final key = planKey.trim().toLowerCase();
    if (key == 'free' || key == 'personal_free') return 0;
    final plan = TmgPlatformV2Service.instance.planById(key);
    final usdBase = plan.monthlyUsd;
    if (usdBase <= 0) return 0;
    if (code == 'USD') return usdBase;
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






