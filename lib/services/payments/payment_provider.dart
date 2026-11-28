enum GlobalGatewayType {
  stripeCard,
  paypal,
  mobileMoney,
  bankTransfer,
}

class PaymentMethodOption {
  final GlobalGatewayType gateway;
  final String id;
  final String title;
  final String subtitle;
  final bool isRecommended;

  const PaymentMethodOption({
    required this.gateway,
    required this.id,
    required this.title,
    required this.subtitle,
    this.isRecommended = false,
  });
}

class PaymentCheckoutResult {
  final bool success;
  final String transactionReference;
  final String gatewayId;
  final double amount;
  final String currencyCode;
  final String message;

  const PaymentCheckoutResult({
    required this.success,
    required this.transactionReference,
    required this.gatewayId,
    required this.amount,
    required this.currencyCode,
    required this.message,
  });
}

abstract class PaymentProvider {
  GlobalGatewayType get gatewayType;
  String get providerId;
  String get displayName;

  bool supportsCurrency(String currencyCode);

  Future<PaymentCheckoutResult> initiateCheckout({
    required String businessId,
    required String planKey,
    required double amount,
    required String currencyCode,
    String? customerEmail,
    String? customerPhone,
  });
}

class StripeGlobalProvider implements PaymentProvider {
  @override
  GlobalGatewayType get gatewayType => GlobalGatewayType.stripeCard;

  @override
  String get providerId => 'stripe_global';

  @override
  String get displayName => 'Credit / Debit Card (Visa, Mastercard, Apple Pay)';

  @override
  bool supportsCurrency(String currencyCode) => currencyCode.trim().isNotEmpty;

  @override
  Future<PaymentCheckoutResult> initiateCheckout({
    required String businessId,
    required String planKey,
    required double amount,
    required String currencyCode,
    String? customerEmail,
    String? customerPhone,
  }) async {
    final ref = 'STR-${DateTime.now().millisecondsSinceEpoch}';
    return PaymentCheckoutResult(
      success: true,
      transactionReference: ref,
      gatewayId: providerId,
      amount: amount,
      currencyCode: currencyCode.toUpperCase(),
      message: 'Stripe checkout initialized for $planKey ($currencyCode ${amount.toStringAsFixed(2)})',
    );
  }
}

class PayPalGlobalProvider implements PaymentProvider {
  @override
  GlobalGatewayType get gatewayType => GlobalGatewayType.paypal;

  @override
  String get providerId => 'paypal_global';

  @override
  String get displayName => 'PayPal International Wallet';

  @override
  bool supportsCurrency(String currencyCode) => currencyCode.trim().isNotEmpty;

  @override
  Future<PaymentCheckoutResult> initiateCheckout({
    required String businessId,
    required String planKey,
    required double amount,
    required String currencyCode,
    String? customerEmail,
    String? customerPhone,
  }) async {
    final ref = 'PPL-${DateTime.now().millisecondsSinceEpoch}';
    return PaymentCheckoutResult(
      success: true,
      transactionReference: ref,
      gatewayId: providerId,
      amount: amount,
      currencyCode: currencyCode.toUpperCase(),
      message: 'PayPal checkout initialized for $planKey ($currencyCode ${amount.toStringAsFixed(2)})',
    );
  }
}

class MobileMoneyRegionalProvider implements PaymentProvider {
  static const Set<String> supportedMobileCurrencies = {'UGX', 'KES', 'TZS', 'RWF'};

  @override
  GlobalGatewayType get gatewayType => GlobalGatewayType.mobileMoney;

  @override
  String get providerId => 'mobile_money_ea';

  @override
  String get displayName => 'Mobile Money (MTN MoMo / Airtel Money / M-Pesa)';

  @override
  bool supportsCurrency(String currencyCode) =>
      supportedMobileCurrencies.contains(currencyCode.trim().toUpperCase());

  @override
  Future<PaymentCheckoutResult> initiateCheckout({
    required String businessId,
    required String planKey,
    required double amount,
    required String currencyCode,
    String? customerEmail,
    String? customerPhone,
  }) async {
    final ref = 'MM-${DateTime.now().millisecondsSinceEpoch}';
    return PaymentCheckoutResult(
      success: true,
      transactionReference: ref,
      gatewayId: providerId,
      amount: amount,
      currencyCode: currencyCode.toUpperCase(),
      message: 'Mobile Money prompt sent to ${customerPhone ?? "registered phone"}',
    );
  }
}

class BankTransferProvider implements PaymentProvider {
  @override
  GlobalGatewayType get gatewayType => GlobalGatewayType.bankTransfer;

  @override
  String get providerId => 'bank_wire_invoice';

  @override
  String get displayName => 'Bank Transfer / Corporate Invoice';

  @override
  bool supportsCurrency(String currencyCode) => currencyCode.trim().isNotEmpty;

  @override
  Future<PaymentCheckoutResult> initiateCheckout({
    required String businessId,
    required String planKey,
    required double amount,
    required String currencyCode,
    String? customerEmail,
    String? customerPhone,
  }) async {
    final ref = 'INV-${DateTime.now().millisecondsSinceEpoch}';
    return PaymentCheckoutResult(
      success: true,
      transactionReference: ref,
      gatewayId: providerId,
      amount: amount,
      currencyCode: currencyCode.toUpperCase(),
      message: 'Corporate invoice generated ($ref) for $currencyCode ${amount.toStringAsFixed(2)}',
    );
  }
}

class PaymentProviderRouter {
  static final List<PaymentProvider> allProviders = [
    StripeGlobalProvider(),
    PayPalGlobalProvider(),
    MobileMoneyRegionalProvider(),
    BankTransferProvider(),
  ];

  static List<PaymentMethodOption> optionsForCurrency(String currencyCode) {
    final code = currencyCode.trim().toUpperCase();
    final isMobileMoneyRegion = MobileMoneyRegionalProvider.supportedMobileCurrencies.contains(code);

    return [
      if (isMobileMoneyRegion)
        const PaymentMethodOption(
          gateway: GlobalGatewayType.mobileMoney,
          id: 'mobile_money_ea',
          title: 'Mobile Money (MTN / Airtel / M-Pesa)',
          subtitle: 'Instant STK Push \u2022 Recommended for East Africa',
          isRecommended: true,
        ),
      PaymentMethodOption(
        gateway: GlobalGatewayType.stripeCard,
        id: 'stripe_global',
        title: 'Credit / Debit Card (Visa, Mastercard, Apple Pay)',
        subtitle: 'Instant Global Card Activation',
        isRecommended: !isMobileMoneyRegion,
      ),
      const PaymentMethodOption(
        gateway: GlobalGatewayType.paypal,
        id: 'paypal_global',
        title: 'PayPal',
        subtitle: 'Pay with PayPal Balance or Linked Card',
      ),
      const PaymentMethodOption(
        gateway: GlobalGatewayType.bankTransfer,
        id: 'bank_wire_invoice',
        title: 'Bank Transfer / Invoice',
        subtitle: 'SWIFT / IBAN / Local Corporate Wire',
      ),
    ];
  }

  static PaymentProvider byGateway(GlobalGatewayType gateway) {
    return allProviders.firstWhere(
      (p) => p.gatewayType == gateway,
      orElse: () => StripeGlobalProvider(),
    );
  }
}