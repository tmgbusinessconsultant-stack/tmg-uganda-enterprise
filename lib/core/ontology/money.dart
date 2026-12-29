import '../utils/currency_service.dart';

/// TMG Intelligence Platform Blueprint v1.0 — Contract 2: Global Money Abstraction
class Money {
  final double amount;
  final String currencyCode;

  const Money({required this.amount, required this.currencyCode});

  factory Money.zero(String currencyCode) => Money(
    amount: 0.0,
    currencyCode: currencyCode.trim().isEmpty
        ? 'USD'
        : currencyCode.trim().toUpperCase(),
  );

  Money operator +(Money other) {
    _assertSameCurrency(other);
    return Money(amount: amount + other.amount, currencyCode: currencyCode);
  }

  Money operator -(Money other) {
    _assertSameCurrency(other);
    return Money(amount: amount - other.amount, currencyCode: currencyCode);
  }

  Money scale(double factor) =>
      Money(amount: amount * factor, currencyCode: currencyCode);

  bool get isPositive => amount > 0;
  bool get isNegative => amount < 0;

  String format() => CurrencyService.format(amount, currencyCode);

  void _assertSameCurrency(Money other) {
    if (currencyCode.toUpperCase() != other.currencyCode.toUpperCase()) {
      throw StateError(
        'Currency mismatch: cannot combine $currencyCode and ${other.currencyCode} without FX conversion.',
      );
    }
  }

  Map<String, dynamic> toMap() => {
    'amount': amount,
    'currencyCode': currencyCode.toUpperCase(),
  };

  factory Money.fromMap(
    Map<String, dynamic> map, {
    String fallbackCurrency = 'USD',
  }) => Money(
    amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
    currencyCode: (map['currencyCode'] ?? fallbackCurrency)
        .toString()
        .toUpperCase(),
  );

  @override
  String toString() => format();

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.amount == amount &&
      other.currencyCode.toUpperCase() == currencyCode.toUpperCase();

  @override
  int get hashCode => Object.hash(amount, currencyCode.toUpperCase());
}
