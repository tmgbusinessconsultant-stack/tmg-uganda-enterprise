import 'dart:convert';
import 'dart:typed_data';

import 'package:hive_flutter/hive_flutter.dart';

import '../../core/constants/business_types.dart';

enum TelecomOperator {
  ooredooQa('Ooredoo Qatar', 'QA', 'QAR', '*140#', '*129*'),
  vodafoneQa('Vodafone Qatar', 'QA', 'QAR', '*100#', '*128*'),
  mtnUg('MTN Uganda', 'UG', 'UGX', '*165#', '*130*'),
  airtelUg('Airtel Uganda', 'UG', 'UGX', '*185#', '*130*');

  const TelecomOperator(
    this.label,
    this.countryCode,
    this.currency,
    this.agentUssd,
    this.voucherRedeemPrefix,
  );
  final String label;
  final String countryCode;
  final String currency;
  final String agentUssd;
  final String voucherRedeemPrefix;
}

enum TelecomBundleCategory {
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly'),
  combo('Combo'),
  roaming('GCC / Dubai Roaming');

  const TelecomBundleCategory(this.label);
  final String label;
}

class TelecomBundleOffer {
  const TelecomBundleOffer({
    required this.id,
    required this.operator,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.currency,
  });
  final String id;
  final TelecomOperator operator;
  final TelecomBundleCategory category;
  final String title;
  final String subtitle;
  final double price;
  final String currency;
}

class TelecomVoucherPin {
  TelecomVoucherPin({
    required this.id,
    required this.businessId,
    required this.operator,
    required this.denomination,
    required this.pinCode,
    this.batchNumber = '',
    this.sold = false,
    this.soldToPhone = '',
  });
  final String id;
  final String businessId;
  final TelecomOperator operator;
  final double denomination;
  final String pinCode;
  final String batchNumber;
  bool sold;
  String soldToPhone;
  String get formattedPin {
    final clean = pinCode.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (clean.length < 8) return pinCode;
    final buf = StringBuffer();
    for (var i = 0; i < clean.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(clean[i]);
    }
    return buf.toString();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'businessId': businessId,
    'operator': operator.name,
    'denomination': denomination,
    'pinCode': TelecomCounterService._encodePin(pinCode),
    'batchNumber': batchNumber,
    'sold': sold,
    'soldToPhone': soldToPhone,
  };
  factory TelecomVoucherPin.fromJson(Map<String, dynamic> map) {
    final op = TelecomOperator.values.firstWhere(
      (e) => e.name == (map['operator'] ?? '').toString(),
      orElse: () => TelecomOperator.ooredooQa,
    );
    return TelecomVoucherPin(
      id: (map['id'] ?? '').toString(),
      businessId: (map['businessId'] ?? '').toString(),
      operator: op,
      denomination: (map['denomination'] as num?)?.toDouble() ?? 0,
      pinCode: TelecomCounterService._decodePin(
        (map['pinCode'] ?? '').toString(),
      ),
      batchNumber: (map['batchNumber'] ?? '').toString(),
      sold: map['sold'] == true,
      soldToPhone: (map['soldToPhone'] ?? '').toString(),
    );
  }
}

class TelecomTransaction {
  const TelecomTransaction({
    required this.id,
    required this.businessId,
    required this.branchId,
    required this.operator,
    required this.phoneNumber,
    required this.packageName,
    required this.amount,
    required this.commission,
    required this.currency,
    required this.fulfillmentMethod,
    required this.cashierName,
    required this.timestampIso,
  });
  final String id;
  final String businessId;
  final String branchId;
  final TelecomOperator operator;
  final String phoneNumber;
  final String packageName;
  final double amount;
  final double commission;
  final String currency;
  final String fulfillmentMethod;
  final String cashierName;
  final String timestampIso;
  Map<String, dynamic> toJson() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'operator': operator.name,
    'phoneNumber': phoneNumber,
    'packageName': packageName,
    'amount': amount,
    'commission': commission,
    'currency': currency,
    'fulfillmentMethod': fulfillmentMethod,
    'cashierName': cashierName,
    'timestampIso': timestampIso,
  };
  factory TelecomTransaction.fromJson(Map<String, dynamic> map) {
    final op = TelecomOperator.values.firstWhere(
      (e) => e.name == (map['operator'] ?? '').toString(),
      orElse: () => TelecomOperator.ooredooQa,
    );
    return TelecomTransaction(
      id: (map['id'] ?? '').toString(),
      businessId: (map['businessId'] ?? '').toString(),
      branchId: (map['branchId'] ?? '').toString(),
      operator: op,
      phoneNumber: (map['phoneNumber'] ?? '').toString(),
      packageName: (map['packageName'] ?? '').toString(),
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      commission: (map['commission'] as num?)?.toDouble() ?? 0,
      currency: (map['currency'] ?? 'QAR').toString(),
      fulfillmentMethod: (map['fulfillmentMethod'] ?? 'AGENT_USSD').toString(),
      cashierName: (map['cashierName'] ?? 'Cashier').toString(),
      timestampIso: (map['timestampIso'] ?? '').toString(),
    );
  }
}

class TelecomDailySummary {
  const TelecomDailySummary({
    required this.totalSales,
    required this.totalCommission,
    required this.transactionCount,
    required this.topOperatorLabel,
  });
  final double totalSales;
  final double totalCommission;
  final int transactionCount;
  final String topOperatorLabel;
}

class TelecomCounterService {
  static const String _boxName = 'tmg_telecom_counter_v1';
  static String _encodePin(String raw) {
    final bytes = utf8.encode(raw);
    const key = <int>[84, 77, 71, 80, 73, 78, 57, 55];
    final out = Uint8List(bytes.length);
    for (var i = 0; i < bytes.length; i++) {
      out[i] = bytes[i] ^ key[i % key.length];
    }
    return 'enc:${base64Encode(out)}';
  }

  static String _decodePin(String stored) {
    if (!stored.startsWith('enc:')) {
      return stored;
    }
    try {
      final raw = base64Decode(stored.substring(4));
      const key = <int>[84, 77, 71, 80, 73, 78, 57, 55];
      final out = Uint8List(raw.length);
      for (var i = 0; i < raw.length; i++) {
        out[i] = raw[i] ^ key[i % key.length];
      }
      return utf8.decode(out);
    } catch (_) {
      return stored;
    }
  }

  static bool _loaded = false;
  static final Map<String, bool> _businessOverrides = <String, bool>{};
  static final Map<String, double> _commissionRates = <String, double>{};
  static final Map<String, String> _customUssdCodes = <String, String>{};
  static final List<TelecomVoucherPin> _voucherVault = <TelecomVoucherPin>[];
  static final List<TelecomTransaction> _transactions = <TelecomTransaction>[];

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      if (!Hive.isBoxOpen(_boxName)) {
        await Hive.initFlutter();
      }
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final rawOverrides = box.get('overrides');
      if (rawOverrides is String && rawOverrides.isNotEmpty) {
        final decoded = jsonDecode(rawOverrides) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is bool) _businessOverrides[k] = v;
        });
      }
      final rawRates = box.get('rates');
      if (rawRates is String && rawRates.isNotEmpty) {
        final decoded = jsonDecode(rawRates) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is num) _commissionRates[k] = v.toDouble();
        });
      }
      final rawUssd = box.get('customUssd');
      if (rawUssd is String && rawUssd.isNotEmpty) {
        final decoded = jsonDecode(rawUssd) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is String && v.trim().isNotEmpty) {
            _customUssdCodes[k] = v.trim();
          }
        });
      }
      final rawPins = box.get('pins');
      if (rawPins is String && rawPins.isNotEmpty) {
        final list = jsonDecode(rawPins) as List<dynamic>;
        _voucherVault
          ..clear()
          ..addAll(
            list.whereType<Map>().map(
              (m) => TelecomVoucherPin.fromJson(Map<String, dynamic>.from(m)),
            ),
          );
      }
      final rawTxs = box.get('transactions');
      if (rawTxs is String && rawTxs.isNotEmpty) {
        final list = jsonDecode(rawTxs) as List<dynamic>;
        _transactions
          ..clear()
          ..addAll(
            list.whereType<Map>().map(
              (m) => TelecomTransaction.fromJson(Map<String, dynamic>.from(m)),
            ),
          );
      }
    } catch (_) {}
    _loaded = true;
  }

  static Future<void> _persist() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put('overrides', jsonEncode(_businessOverrides));
      await box.put('rates', jsonEncode(_commissionRates));
      await box.put('customUssd', jsonEncode(_customUssdCodes));
      await box.put(
        'pins',
        jsonEncode(_voucherVault.map((e) => e.toJson()).toList()),
      );
      await box.put(
        'transactions',
        jsonEncode(_transactions.take(2500).map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  static bool isEnabledForBusiness({
    required String businessId,
    required BusinessType businessType,
  }) {
    if (_businessOverrides.containsKey(businessId)) {
      return _businessOverrides[businessId]!;
    }
    return const {
      BusinessType.retail,
      BusinessType.pharmacy,
      BusinessType.restaurant,
      BusinessType.hardware,
      BusinessType.service,
      BusinessType.fuel,
      BusinessType.custom,
    }.contains(businessType);
  }

  static Future<void> setOverrideForBusiness(
    String businessId,
    bool enabled,
  ) async {
    _businessOverrides[businessId] = enabled;
    await _persist();
  }

  static String getCustomUssdCode(String businessId, TelecomOperator operator) {
    final key = '${businessId}_${operator.name}';
    return _customUssdCodes[key] ?? operator.agentUssd;
  }

  static Future<void> setCustomUssdCode(
    String businessId,
    TelecomOperator operator,
    String code,
  ) async {
    final key = '${businessId}_${operator.name}';
    final clean = code.trim();
    if (clean.isEmpty || clean == operator.agentUssd) {
      _customUssdCodes.remove(key);
    } else {
      _customUssdCodes[key] = clean;
    }
    await _persist();
  }

  static String buildDialableUssd({
    required String businessId,
    required TelecomOperator operator,
    required String customerPhone,
    required double amount,
  }) {
    var template = getCustomUssdCode(businessId, operator);
    final digits = customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final amtStr = amount > 0 ? amount.toStringAsFixed(0) : '';
    template = template
        .replaceAll('{phone}', digits)
        .replaceAll('{amount}', amtStr);
    return template;
  }

  static double getCommissionPercent(String businessId) {
    return _commissionRates[businessId] ?? 5.0;
  }

  static Future<void> setCommissionPercent(
    String businessId,
    double pct,
  ) async {
    _commissionRates[businessId] = pct.clamp(0.0, 30.0);
    await _persist();
  }

  static List<TelecomTransaction> transactionsForBusiness(String businessId) {
    return _transactions.where((t) => t.businessId == businessId).toList();
  }

  static Map<String, TelecomDailySummary> todaySummaryByCurrency(
    String businessId,
  ) {
    final todayPrefix = DateTime.now().toIso8601String().substring(0, 10);
    final todayTxs = _transactions
        .where(
          (t) =>
              t.businessId == businessId &&
              t.timestampIso.startsWith(todayPrefix),
        )
        .toList();
    final grouped = <String, List<TelecomTransaction>>{};
    for (final tx in todayTxs) {
      grouped.putIfAbsent(tx.currency, () => <TelecomTransaction>[]).add(tx);
    }
    final result = <String, TelecomDailySummary>{};
    grouped.forEach((curr, list) {
      double sales = 0;
      double comm = 0;
      final opCounts = <String, int>{};
      for (final tx in list) {
        sales += tx.amount;
        comm += tx.commission;
        opCounts[tx.operator.label] = (opCounts[tx.operator.label] ?? 0) + 1;
      }
      var topOp = 'None yet';
      var topCount = 0;
      opCounts.forEach((label, count) {
        if (count > topCount) {
          topCount = count;
          topOp = label;
        }
      });
      result[curr] = TelecomDailySummary(
        totalSales: sales,
        totalCommission: comm,
        transactionCount: list.length,
        topOperatorLabel: topOp,
      );
    });
    return result;
  }

  static Future<void> recordTransaction(TelecomTransaction tx) async {
    _transactions.insert(0, tx);
    await _persist();
  }

  static TelecomOperator? detectOperatorFromPhone(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    String local = digits;
    if (local.startsWith('974')) {
      local = local.substring(3);
    } else if (local.startsWith('256')) {
      local = local.substring(3);
    }
    if (local.startsWith('0') && local.length > 1) local = local.substring(1);
    if (local.length >= 2) {
      final p2 = local.substring(0, 2);
      if (const {'33', '50', '55', '66'}.contains(p2)) {
        return TelecomOperator.ooredooQa;
      }
      if (const {'30', '31', '51', '70', '71', '77'}.contains(p2) &&
          digits.startsWith('974')) {
        return TelecomOperator.vodafoneQa;
      }
      if (const {'77', '78', '76', '39'}.contains(p2)) {
        return TelecomOperator.mtnUg;
      }
      if (const {'70', '75', '74', '20'}.contains(p2)) {
        return TelecomOperator.airtelUg;
      }
    }
    return null;
  }

  static List<TelecomBundleOffer> defaultCatalogForOperator(
    TelecomOperator op,
  ) {
    switch (op) {
      case TelecomOperator.ooredooQa:
        return const [
          TelecomBundleOffer(
            id: 'oor_daily_5',
            operator: TelecomOperator.ooredooQa,
            category: TelecomBundleCategory.daily,
            title: 'Ooredoo Daily 500 MB + 15 Min',
            subtitle: '24 Hours Local Data & Calls',
            price: 5,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'oor_weekly_20',
            operator: TelecomOperator.ooredooQa,
            category: TelecomBundleCategory.weekly,
            title: 'Ooredoo Weekly 3 GB Data',
            subtitle: '7 Days High-Speed 5G Data',
            price: 20,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'oor_monthly_35',
            operator: TelecomOperator.ooredooQa,
            category: TelecomBundleCategory.monthly,
            title: 'Ooredoo Hala Monthly 35',
            subtitle: '30 Days Data + Local Minutes',
            price: 35,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'oor_combo_60',
            operator: TelecomOperator.ooredooQa,
            category: TelecomBundleCategory.combo,
            title: 'Ooredoo Flexi Combo 60',
            subtitle: '30 Days Local + International Flexi Points',
            price: 60,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'oor_roam_dubai_35',
            operator: TelecomOperator.ooredooQa,
            category: TelecomBundleCategory.roaming,
            title: 'Ooredoo Passport GCC / Dubai 1 GB',
            subtitle: '7 Days UAE / Dubai & GCC Roaming Data + Mins',
            price: 35,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'oor_roam_dubai_100',
            operator: TelecomOperator.ooredooQa,
            category: TelecomBundleCategory.roaming,
            title: 'Ooredoo Passport GCC / Dubai Weekly Pro',
            subtitle: '7 Days High-Quota UAE / GCC Roaming Pack',
            price: 100,
            currency: 'QAR',
          ),
        ];
      case TelecomOperator.vodafoneQa:
        return const [
          TelecomBundleOffer(
            id: 'vf_daily_5',
            operator: TelecomOperator.vodafoneQa,
            category: TelecomBundleCategory.daily,
            title: 'Vodafone Daily 500 MB',
            subtitle: '24 Hours Instant Data Top-Up',
            price: 5,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'vf_weekly_20',
            operator: TelecomOperator.vodafoneQa,
            category: TelecomBundleCategory.weekly,
            title: 'Vodafone Weekly 3.5 GB',
            subtitle: '7 Days 5G Data Pack',
            price: 20,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'vf_monthly_35',
            operator: TelecomOperator.vodafoneQa,
            category: TelecomBundleCategory.monthly,
            title: 'Vodafone Combo Monthly 35',
            subtitle: '30 Days Data + Local Calls',
            price: 35,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'vf_combo_65',
            operator: TelecomOperator.vodafoneQa,
            category: TelecomBundleCategory.combo,
            title: 'Vodafone International Combo 65',
            subtitle: '30 Days Data + International Minutes',
            price: 65,
            currency: 'QAR',
          ),
          TelecomBundleOffer(
            id: 'vf_roam_dubai_35',
            operator: TelecomOperator.vodafoneQa,
            category: TelecomBundleCategory.roaming,
            title: 'Vodafone GCC / Dubai Roaming Pass',
            subtitle: '7 Days UAE / Dubai Roaming Data & Calls',
            price: 35,
            currency: 'QAR',
          ),
        ];
      case TelecomOperator.airtelUg:
        return const [
          TelecomBundleOffer(
            id: 'air_daily_1000',
            operator: TelecomOperator.airtelUg,
            category: TelecomBundleCategory.daily,
            title: 'Airtel 1,000 UGX Exact Daily Bundle',
            subtitle: '24 Hours Single-Denomination Data / Voice',
            price: 1000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'air_daily_2000',
            operator: TelecomOperator.airtelUg,
            category: TelecomBundleCategory.daily,
            title: 'Airtel 2,000 UGX Daily Chill Pack',
            subtitle: '24 Hours Data + Airtel Minutes',
            price: 2000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'air_weekly_5000',
            operator: TelecomOperator.airtelUg,
            category: TelecomBundleCategory.weekly,
            title: 'Airtel 5,000 UGX Weekly Bundle',
            subtitle: '7 Days Data + Voice Combo',
            price: 5000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'air_monthly_20000',
            operator: TelecomOperator.airtelUg,
            category: TelecomBundleCategory.monthly,
            title: 'Airtel 20,000 UGX Monthly Bundle',
            subtitle: '30 Days Monthly Data + Calls',
            price: 20000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'air_roam_uae_25000',
            operator: TelecomOperator.airtelUg,
            category: TelecomBundleCategory.roaming,
            title: 'Airtel One-Network / UAE Travel Pack',
            subtitle: 'International Roaming Data & Calls',
            price: 25000,
            currency: 'UGX',
          ),
        ];
      case TelecomOperator.mtnUg:
        return const [
          TelecomBundleOffer(
            id: 'mtn_daily_1000',
            operator: TelecomOperator.mtnUg,
            category: TelecomBundleCategory.daily,
            title: 'MTN 1,000 UGX Exact Daily Bundle',
            subtitle: '24 Hours Single-Denomination Data / Voice',
            price: 1000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'mtn_weekly_5000',
            operator: TelecomOperator.mtnUg,
            category: TelecomBundleCategory.weekly,
            title: 'MTN 5,000 UGX Weekly Freedom Pack',
            subtitle: '7 Days Non-Expiry / Weekly Data',
            price: 5000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'mtn_combo_10000',
            operator: TelecomOperator.mtnUg,
            category: TelecomBundleCategory.combo,
            title: 'MTN 10,000 UGX Gaga Voice + Data Combo',
            subtitle: 'All-Net Minutes + High-Speed Data',
            price: 10000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'mtn_monthly_30000',
            operator: TelecomOperator.mtnUg,
            category: TelecomBundleCategory.monthly,
            title: 'MTN 30,000 UGX Monthly Bundle',
            subtitle: '30 Days Monthly Data + Voice',
            price: 30000,
            currency: 'UGX',
          ),
          TelecomBundleOffer(
            id: 'mtn_roam_uae_35000',
            operator: TelecomOperator.mtnUg,
            category: TelecomBundleCategory.roaming,
            title: 'MTN Travel / UAE & GCC Roaming Pack',
            subtitle: 'International Roaming Data & Calls',
            price: 35000,
            currency: 'UGX',
          ),
        ];
    }
  }

  static List<TelecomVoucherPin> availablePinsFor({
    required String businessId,
    required TelecomOperator operator,
  }) {
    return _voucherVault
        .where(
          (v) =>
              v.businessId == businessId && v.operator == operator && !v.sold,
        )
        .toList();
  }

  static Future<void> addVoucherPin({
    required String businessId,
    required TelecomOperator operator,
    required double denomination,
    required String pinCode,
    String batchNumber = '',
  }) async {
    final clean = pinCode.trim();
    if (clean.isEmpty) return;
    _voucherVault.add(
      TelecomVoucherPin(
        id: 'vpin${DateTime.now().microsecondsSinceEpoch}',
        businessId: businessId,
        operator: operator,
        denomination: denomination,
        pinCode: clean,
        batchNumber: batchNumber.trim(),
      ),
    );
    await _persist();
  }

  static Future<TelecomVoucherPin?> consumeMatchingPin({
    required String businessId,
    required TelecomOperator operator,
    required double denomination,
    required String recipientPhone,
  }) async {
    for (final v in _voucherVault) {
      if (v.businessId == businessId &&
          v.operator == operator &&
          !v.sold &&
          (v.denomination - denomination).abs() < 0.01) {
        v.sold = true;
        v.soldToPhone = recipientPhone;
        await _persist();
        return v;
      }
    }
    return null;
  }
}
