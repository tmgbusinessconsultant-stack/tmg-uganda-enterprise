import '../models/money_amount.dart';

class CurrencyNeutralAdapter {
  static double readAmount(
    Map<String, dynamic> map, {
    required String neutralKey,
    List<String> legacyKeys = const [],
    double fallback = 0.0,
  }) {
    final direct = map[neutralKey];
    for (final key in legacyKeys) {
      final legacyVal = map[key];
      if (legacyVal is num) {
        if (direct is! num || legacyVal.toDouble() != direct.toDouble()) {
          return legacyVal.toDouble();
        }
      }
    }
    if (direct is num) return direct.toDouble();
    return fallback;
  }

  static String readCurrency(
    Map<String, dynamic> map, {
    String fallbackCurrency = 'USD',
  }) {
    final raw =
        (map['currencyCode'] ?? map['primaryCurrency'] ?? map['currency'] ?? '')
            .toString()
            .trim();
    return raw.isNotEmpty ? raw.toUpperCase() : fallbackCurrency;
  }

  static MoneyAmount readMoney(
    Map<String, dynamic> map, {
    required String neutralKey,
    List<String> legacyKeys = const [],
    String fallbackCurrency = 'USD',
    double fallbackAmount = 0.0,
  }) {
    return MoneyAmount(
      amount: readAmount(
        map,
        neutralKey: neutralKey,
        legacyKeys: legacyKeys,
        fallback: fallbackAmount,
      ),
      currencyCode: readCurrency(map, fallbackCurrency: fallbackCurrency),
    );
  }
}
