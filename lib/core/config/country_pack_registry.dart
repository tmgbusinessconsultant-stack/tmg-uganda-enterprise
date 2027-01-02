import 'dart:math' as math;

enum FinancialCustodyModel {
  partnerLicensed,
  bankDirect,
  tmgLicensed,
  cashAndOffline,
}

enum CountryRegulatoryStatus { approved, sandboxOnly, pendingLegalApproval }

class IsoCurrencyMetadata {
  final String currencyCode;
  final int minorUnits;
  final String symbol;

  const IsoCurrencyMetadata({
    required this.currencyCode,
    required this.minorUnits,
    required this.symbol,
  });

  int toMinorUnits(double majorAmount) {
    final factor = math.pow(10, minorUnits).toInt();
    return (majorAmount * factor).round();
  }

  double fromMinorUnits(int minorAmount) {
    final factor = math.pow(10, minorUnits).toDouble();
    return minorAmount / factor;
  }

  String formatMinor(int minorAmount) {
    final major = fromMinorUnits(minorAmount);
    return '$currencyCode ${major.toStringAsFixed(minorUnits)}';
  }
}

class CountryPack {
  final String countryCode;
  final String countryName;
  final List<String> supportedCurrencies;
  final String defaultCurrencyCode;
  final double standardVatPercent;
  final String taxIdLabel;
  final List<String> approvedPaymentRails;
  final List<String> approvedPayoutRails;
  final FinancialCustodyModel custodyModel;
  final CountryRegulatoryStatus regulatoryStatus;
  final bool requiresInCountryDataResidency;

  const CountryPack({
    required this.countryCode,
    required this.countryName,
    required this.supportedCurrencies,
    required this.defaultCurrencyCode,
    required this.standardVatPercent,
    required this.taxIdLabel,
    required this.approvedPaymentRails,
    required this.approvedPayoutRails,
    required this.custodyModel,
    required this.regulatoryStatus,
    this.requiresInCountryDataResidency = false,
  });

  bool get isLiveMoneyApproved =>
      regulatoryStatus == CountryRegulatoryStatus.approved;

  bool supportsCurrency(String currencyCode) =>
      supportedCurrencies.contains(currencyCode.trim().toUpperCase());

  bool supportsPaymentRail(String railId) =>
      approvedPaymentRails.contains(railId.trim().toLowerCase());
}

class CountryPackRegistry {
  static const Map<String, IsoCurrencyMetadata> currencies = {
    'QAR': IsoCurrencyMetadata(
      currencyCode: 'QAR',
      minorUnits: 2,
      symbol: 'QR',
    ),
    'AED': IsoCurrencyMetadata(
      currencyCode: 'AED',
      minorUnits: 2,
      symbol: 'AED',
    ),
    'SAR': IsoCurrencyMetadata(
      currencyCode: 'SAR',
      minorUnits: 2,
      symbol: 'SAR',
    ),
    'KWD': IsoCurrencyMetadata(
      currencyCode: 'KWD',
      minorUnits: 3,
      symbol: 'KD',
    ),
    'BHD': IsoCurrencyMetadata(
      currencyCode: 'BHD',
      minorUnits: 3,
      symbol: 'BD',
    ),
    'OMR': IsoCurrencyMetadata(
      currencyCode: 'OMR',
      minorUnits: 3,
      symbol: 'OMR',
    ),
    'JOD': IsoCurrencyMetadata(
      currencyCode: 'JOD',
      minorUnits: 3,
      symbol: 'JD',
    ),
    'UGX': IsoCurrencyMetadata(
      currencyCode: 'UGX',
      minorUnits: 0,
      symbol: 'UGX',
    ),
    'RWF': IsoCurrencyMetadata(
      currencyCode: 'RWF',
      minorUnits: 0,
      symbol: 'RWF',
    ),
    'JPY': IsoCurrencyMetadata(currencyCode: 'JPY', minorUnits: 0, symbol: '¥'),
    'KES': IsoCurrencyMetadata(
      currencyCode: 'KES',
      minorUnits: 2,
      symbol: 'KES',
    ),
    'TZS': IsoCurrencyMetadata(
      currencyCode: 'TZS',
      minorUnits: 2,
      symbol: 'TZS',
    ),
    'ZAR': IsoCurrencyMetadata(
      currencyCode: 'ZAR',
      minorUnits: 2,
      symbol: 'ZAR',
    ),
    'USD': IsoCurrencyMetadata(
      currencyCode: 'USD',
      minorUnits: 2,
      symbol: '\$',
    ),
    'EUR': IsoCurrencyMetadata(currencyCode: 'EUR', minorUnits: 2, symbol: '€'),
    'GBP': IsoCurrencyMetadata(currencyCode: 'GBP', minorUnits: 2, symbol: '£'),
  };

  static const Map<String, CountryPack> packs = {
    'QA': CountryPack(
      countryCode: 'QA',
      countryName: 'Qatar',
      supportedCurrencies: ['QAR', 'USD'],
      defaultCurrencyCode: 'QAR',
      standardVatPercent: 0.0,
      taxIdLabel: 'TIN',
      approvedPaymentRails: ['qpay', 'stripe', 'paypal', 'bank_transfer'],
      approvedPayoutRails: ['qpay_qatar', 'qatar_iban_wire'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
      requiresInCountryDataResidency: true,
    ),
    'AE': CountryPack(
      countryCode: 'AE',
      countryName: 'United Arab Emirates',
      supportedCurrencies: ['AED', 'USD'],
      defaultCurrencyCode: 'AED',
      standardVatPercent: 5.0,
      taxIdLabel: 'TRN',
      approvedPaymentRails: ['stripe', 'tap', 'paypal', 'bank_transfer'],
      approvedPayoutRails: ['uae_fts_iban', 'stripe_connect'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
    ),
    'SA': CountryPack(
      countryCode: 'SA',
      countryName: 'Saudi Arabia',
      supportedCurrencies: ['SAR', 'USD'],
      defaultCurrencyCode: 'SAR',
      standardVatPercent: 15.0,
      taxIdLabel: 'VAT Number',
      approvedPaymentRails: ['mada', 'tap', 'stripe', 'bank_transfer'],
      approvedPayoutRails: ['sarie_iban', 'stripe_connect'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
      requiresInCountryDataResidency: true,
    ),
    'KW': CountryPack(
      countryCode: 'KW',
      countryName: 'Kuwait',
      supportedCurrencies: ['KWD', 'USD'],
      defaultCurrencyCode: 'KWD',
      standardVatPercent: 0.0,
      taxIdLabel: 'Tax Card',
      approvedPaymentRails: ['knet', 'tap', 'myfatoorah', 'bank_transfer'],
      approvedPayoutRails: ['kw_iban_wire'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
    ),
    'OM': CountryPack(
      countryCode: 'OM',
      countryName: 'Oman',
      supportedCurrencies: ['OMR', 'USD'],
      defaultCurrencyCode: 'OMR',
      standardVatPercent: 5.0,
      taxIdLabel: 'VATIN',
      approvedPaymentRails: ['thawani', 'tap', 'bank_transfer'],
      approvedPayoutRails: ['om_iban_wire'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
    ),
    'UG': CountryPack(
      countryCode: 'UG',
      countryName: 'Uganda',
      supportedCurrencies: ['UGX', 'USD'],
      defaultCurrencyCode: 'UGX',
      standardVatPercent: 18.0,
      taxIdLabel: 'TIN',
      approvedPaymentRails: [
        'mtn_momo',
        'airtel_money',
        'pesapal',
        'flutterwave',
        'bank_transfer',
      ],
      approvedPayoutRails: ['mtn_momo', 'airtel_money', 'flutterwave_bank'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
    ),
    'KE': CountryPack(
      countryCode: 'KE',
      countryName: 'Kenya',
      supportedCurrencies: ['KES', 'USD'],
      defaultCurrencyCode: 'KES',
      standardVatPercent: 16.0,
      taxIdLabel: 'KRA PIN',
      approvedPaymentRails: [
        'mpesa',
        'pesapal',
        'flutterwave',
        'bank_transfer',
      ],
      approvedPayoutRails: ['mpesa_b2c', 'flutterwave_bank'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
    ),
    'GB': CountryPack(
      countryCode: 'GB',
      countryName: 'United Kingdom',
      supportedCurrencies: ['GBP', 'EUR', 'USD'],
      defaultCurrencyCode: 'GBP',
      standardVatPercent: 20.0,
      taxIdLabel: 'VAT Reg No',
      approvedPaymentRails: ['stripe', 'paypal', 'faster_payments'],
      approvedPayoutRails: ['stripe_connect', 'uk_faster_payments'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
    ),
    'US': CountryPack(
      countryCode: 'US',
      countryName: 'United States',
      supportedCurrencies: ['USD'],
      defaultCurrencyCode: 'USD',
      standardVatPercent: 0.0,
      taxIdLabel: 'EIN',
      approvedPaymentRails: ['stripe', 'paypal', 'ach'],
      approvedPayoutRails: ['stripe_connect', 'us_ach'],
      custodyModel: FinancialCustodyModel.partnerLicensed,
      regulatoryStatus: CountryRegulatoryStatus.approved,
    ),
  };

  static IsoCurrencyMetadata currencyFor(String code) {
    final clean = code.trim().toUpperCase();
    final meta = currencies[clean];
    if (meta == null) {
      throw ArgumentError.value(
        code,
        'code',
        'Unsupported ISO-4217 currency code: $clean',
      );
    }
    return meta;
  }

  static CountryPack? packForCountry(String countryCode) =>
      packs[countryCode.trim().toUpperCase()];

  static bool canOperateLiveMoney({
    required String countryCode,
    required String currencyCode,
    String? paymentRailId,
  }) {
    final pack = packForCountry(countryCode);
    if (pack == null || !pack.isLiveMoneyApproved) return false;
    if (!pack.supportsCurrency(currencyCode)) return false;
    if (paymentRailId != null &&
        paymentRailId.trim().isNotEmpty &&
        !pack.supportsPaymentRail(paymentRailId)) {
      return false;
    }
    return true;
  }
}
