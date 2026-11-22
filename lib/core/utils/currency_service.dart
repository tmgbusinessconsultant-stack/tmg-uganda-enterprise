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

  static String format(double amount, String currencyCode) {
    final clean = currencyCode.trim().toUpperCase();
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

  static String pricingLabel({
    required MarketConfig market,
    required String plan,
  }) {
    switch (plan.trim().toLowerCase()) {
      case 'free':
        return market.isGlobal ? 'USD 0' : '0 UGX';
      case 'starter':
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
