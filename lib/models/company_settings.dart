import 'business_model.dart';
import '../core/utils/currency_service.dart';

class CompanySettings {
  final String companyId;
  final String companyName;
  final String currencyCode;
  final String currencySymbol;
  final String currencyName;
  final String countryCode;
  final String locale;
  final int decimalPlaces;
  final DateTime createdAt;

  const CompanySettings({
    required this.companyId,
    required this.companyName,
    required this.currencyCode,
    required this.currencySymbol,
    required this.currencyName,
    required this.countryCode,
    this.locale = 'en_US',
    this.decimalPlaces = 2,
    required this.createdAt,
  });

  factory CompanySettings.fromBusiness(BusinessModel biz) {
    final code = biz.currencyCode.trim().isEmpty
        ? 'USD'
        : biz.currencyCode.trim().toUpperCase();
    final opt = CurrencyService.byCode(code);
    return CompanySettings(
      companyId: biz.id,
      companyName: biz.bossName,
      currencyCode: opt.code,
      currencySymbol: opt.symbol,
      currencyName: opt.name,
      countryCode: biz.countryCode.isEmpty ? 'QA' : biz.countryCode,
      locale: 'en_US',
      decimalPlaces: opt.zeroDecimals ? 0 : 2,
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'companyId': companyId,
    'companyName': companyName,
    'currencyCode': currencyCode,
    'currencySymbol': currencySymbol,
    'currencyName': currencyName,
    'countryCode': countryCode,
    'locale': locale,
    'decimalPlaces': decimalPlaces,
    'createdAt': createdAt.toIso8601String(),
  };

  factory CompanySettings.fromJson(Map<String, dynamic> json) {
    final code = (json['currencyCode'] as String? ?? 'USD')
        .trim()
        .toUpperCase();
    final opt = CurrencyService.byCode(code);
    return CompanySettings(
      companyId: json['companyId'] as String? ?? 'default_company',
      companyName: json['companyName'] as String? ?? 'TMG Enterprise',
      currencyCode: opt.code,
      currencySymbol: json['currencySymbol'] as String? ?? opt.symbol,
      currencyName: json['currencyName'] as String? ?? opt.name,
      countryCode: json['countryCode'] as String? ?? 'QA',
      locale: json['locale'] as String? ?? 'en_US',
      decimalPlaces:
          (json['decimalPlaces'] as num?)?.toInt() ??
          (opt.zeroDecimals ? 0 : 2),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
