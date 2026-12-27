import '../core/migration/currency_neutral_adapter.dart';
import '../core/models/money_amount.dart';
import '../services/pos/pos_receipt_security_service.dart';

enum ReceiptStatus { completed, refunded, voided, cancelled }

enum PaymentMethod { cash, mtnMomo, airtelMoney, bankCard, creditPayLater }

extension PaymentMethodLabel on PaymentMethod {
  String get displayName {
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.mtnMomo:
        return 'MTN MoMo';
      case PaymentMethod.airtelMoney:
        return 'Airtel Money';
      case PaymentMethod.bankCard:
        return 'Bank / Card';
      case PaymentMethod.creditPayLater:
        return 'Credit / Pay Later';
    }
  }

  String displayNameFor({bool isGlobal = false}) {
    if (!isGlobal) return displayName;
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.mtnMomo:
        return 'PayPal';
      case PaymentMethod.airtelMoney:
        return 'Stripe / Card';
      case PaymentMethod.bankCard:
        return 'Bank Wire';
      case PaymentMethod.creditPayLater:
        return 'Invoice / Pay Later';
    }
  }

  bool get isCredit => this == PaymentMethod.creditPayLater;
}

class PaymentTender {
  final PaymentMethod method;
  final double amount;
  const PaymentTender({required this.method, required this.amount});
  Map<String, dynamic> toMap() => {'method': method.name, 'amount': amount};
  factory PaymentTender.fromMap(Map<String, dynamic> m) => PaymentTender(
    method: PaymentMethod.values.firstWhere(
      (e) => e.name == m['method'],
      orElse: () => PaymentMethod.cash,
    ),
    amount: (m['amount'] as num?)?.toDouble() ?? 0,
  );
}

class ReceiptLineItem {
  final String itemId;
  final String name;
  final String category;
  final int quantity;
  final double unitPrice;
  final String? batchNumber;
  final DateTime? expiryDate;
  final String? description;
  final String? imageUrl;

  const ReceiptLineItem({
    required this.itemId,
    required this.name,
    this.category = 'General',
    required this.quantity,
    double? unitPrice,
    double? unitPriceUGX,
    this.batchNumber,
    this.expiryDate,
    this.description,
    this.imageUrl,
  }) : unitPrice = unitPrice ?? unitPriceUGX ?? 0.0;

  double get unitPriceUGX => unitPrice;
  double get lineTotal => quantity * unitPrice;
  double get lineTotalUGX => lineTotal;

  MoneyAmount unitPriceMoney(String currencyCode) =>
      MoneyAmount(amount: unitPrice, currencyCode: currencyCode);
  MoneyAmount lineTotalMoney(String currencyCode) =>
      MoneyAmount(amount: lineTotal, currencyCode: currencyCode);

  Map<String, dynamic> toMap() => {
    'itemId': itemId,
    'name': name,
    'category': category,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'unitPriceUGX': unitPrice,
    'batchNumber': batchNumber,
    'expiryDate': expiryDate?.toIso8601String(),
    'description': description,
    'imageUrl': imageUrl,
  };

  factory ReceiptLineItem.fromMap(Map<String, dynamic> m) => ReceiptLineItem(
    itemId: (m['itemId'] as String?) ?? '',
    name: m['name'] as String,
    category: (m['category'] as String?) ?? 'General',
    quantity: (m['quantity'] as num).toInt(),
    unitPrice: CurrencyNeutralAdapter.readAmount(
      m,
      neutralKey: 'unitPrice',
      legacyKeys: const ['unitPriceUGX'],
    ),
    batchNumber: m['batchNumber'] as String?,
    expiryDate: m['expiryDate'] != null
        ? DateTime.parse(m['expiryDate'] as String)
        : null,
    description: m['description'] as String?,
    imageUrl: m['imageUrl'] as String?,
  );
}

class PosReceiptModel {
  final String id;
  final String receiptNumber;
  final String businessId;
  final String? businessName;
  final String branchId;
  final String branchName;
  final String cashierName;
  final String? cashierUserId;
  final String? cashierEmployeeId;
  final String? customerId;
  final String customerName;
  final String? customerPhone;
  final List<ReceiptLineItem> items;
  final double subtotal;
  final double discountAmount;
  final String? discountLabel;
  final double taxRatePercent;
  final double taxAmount;
  final bool taxInclusive;
  final double finalTotal;
  final PaymentMethod paymentMethod;
  final List<PaymentTender> paymentTenders;
  final ReceiptStatus status;
  final String? auditId;
  final String? receiptSignature;
  final bool synced;
  final DateTime? syncedAt;
  final String currencyCode;
  final String? refundOfReceiptNumber;
  final DateTime createdAt;

  const PosReceiptModel({
    required this.id,
    required this.receiptNumber,
    this.businessId = 'biz_001',
    this.businessName,
    required this.branchId,
    required this.branchName,
    required this.cashierName,
    this.cashierUserId,
    this.cashierEmployeeId,
    this.customerId,
    this.customerName = 'Walk-In Customer',
    this.customerPhone,
    required this.items,
    double? subtotal,
    double? subtotalUGX,
    double? discountAmount,
    double? discountUGX,
    this.discountLabel,
    this.taxRatePercent = 0,
    this.taxAmount = 0,
    this.taxInclusive = false,
    double? finalTotal,
    double? finalTotalUGX,
    this.paymentMethod = PaymentMethod.cash,
    this.paymentTenders = const [],
    this.status = ReceiptStatus.completed,
    this.auditId,
    this.receiptSignature,
    this.synced = false,
    this.syncedAt,
    this.currencyCode = 'USD',
    this.refundOfReceiptNumber,
    required this.createdAt,
  }) : subtotal = subtotal ?? subtotalUGX ?? 0.0,
       discountAmount = discountAmount ?? discountUGX ?? 0.0,
       finalTotal = finalTotal ?? finalTotalUGX ?? 0.0;

  double get subtotalUGX => subtotal;
  double get discountUGX => discountAmount;
  double get finalTotalUGX => finalTotal;

  MoneyAmount get subtotalMoney =>
      MoneyAmount(amount: subtotal, currencyCode: currencyCode);
  MoneyAmount get discountMoney =>
      MoneyAmount(amount: discountAmount, currencyCode: currencyCode);
  MoneyAmount get finalTotalMoney =>
      MoneyAmount(amount: finalTotal, currencyCode: currencyCode);

  bool get isCreditSale => paymentMethod == PaymentMethod.creditPayLater;
  bool get isSplitPayment => paymentTenders.length > 1;
  double get tenderedTotal => paymentTenders.fold(0.0, (s, t) => s + t.amount);
  bool get hasValidSignature =>
      PosReceiptSecurityService.verifyReceiptSignature(this);
  String get maskedCustomerPhone =>
      PosReceiptSecurityService.maskPhoneForReceipt(customerPhone);
  static const String _verifyBaseUrl = String.fromEnvironment(
    'TMG_FUNCTIONS_BASE_URL',
    defaultValue: 'https://tmg-render-backend.onrender.com',
  );
  String get qrPassportUrl =>
      '$_verifyBaseUrl/verify/${Uri.encodeComponent(receiptNumber)}';

  PosReceiptModel copyWith({
    ReceiptStatus? status,
    String? auditId,
    String? receiptSignature,
    bool? synced,
    DateTime? syncedAt,
  }) => PosReceiptModel(
    id: id,
    receiptNumber: receiptNumber,
    businessId: businessId,
    businessName: businessName,
    branchId: branchId,
    branchName: branchName,
    cashierName: cashierName,
    cashierUserId: cashierUserId,
    cashierEmployeeId: cashierEmployeeId,
    customerId: customerId,
    customerName: customerName,
    customerPhone: customerPhone,
    items: items,
    subtotal: subtotal,
    discountAmount: discountAmount,
    discountLabel: discountLabel,
    taxRatePercent: taxRatePercent,
    taxAmount: taxAmount,
    taxInclusive: taxInclusive,
    finalTotal: finalTotal,
    paymentMethod: paymentMethod,
    paymentTenders: paymentTenders,
    status: status ?? this.status,
    auditId: auditId ?? this.auditId,
    receiptSignature: receiptSignature ?? this.receiptSignature,
    synced: synced ?? this.synced,
    syncedAt: syncedAt ?? this.syncedAt,
    currencyCode: currencyCode,
    refundOfReceiptNumber: refundOfReceiptNumber,
    createdAt: createdAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'receiptNumber': receiptNumber,
    'businessId': businessId,
    'businessName': businessName,
    'branchId': branchId,
    'branchName': branchName,
    'cashierName': cashierName,
    'cashierUserId': cashierUserId,
    'cashierEmployeeId': cashierEmployeeId,
    'customerId': customerId,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'items': items.map((e) => e.toMap()).toList(),
    'subtotal': subtotal,
    'subtotalUGX': subtotal,
    'discountAmount': discountAmount,
    'discountUGX': discountAmount,
    'discountLabel': discountLabel,
    'taxRatePercent': taxRatePercent,
    'taxAmount': taxAmount,
    'taxInclusive': taxInclusive,
    'finalTotal': finalTotal,
    'finalTotalUGX': finalTotal,
    'paymentMethod': paymentMethod.index,
    'paymentMethodName': paymentMethod.name,
    'paymentTenders': paymentTenders.map((e) => e.toMap()).toList(),
    'status': status.index,
    'statusName': status.name,
    'auditId': auditId,
    'receiptSignature': receiptSignature,
    'synced': synced,
    'syncedAt': syncedAt?.toIso8601String(),
    'currencyCode': currencyCode,
    'refundOfReceiptNumber': refundOfReceiptNumber,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PosReceiptModel.fromMap(
    Map<String, dynamic> m, {
    String fallbackCurrency = 'USD',
  }) {
    final pmName = m['paymentMethodName'] as String?;
    final pmIdx = (m['paymentMethod'] as int?) ?? 0;
    final resolvedPm = pmName != null
        ? PaymentMethod.values.firstWhere(
            (e) => e.name == pmName,
            orElse: () =>
                PaymentMethod.values[pmIdx.clamp(
                  0,
                  PaymentMethod.values.length - 1,
                )],
          )
        : PaymentMethod.values[pmIdx.clamp(0, PaymentMethod.values.length - 1)];
    final stName = m['statusName'] as String?;
    final stIdx = (m['status'] as int?) ?? 0;
    final resolvedStatus = stName != null
        ? ReceiptStatus.values.firstWhere(
            (e) => e.name == stName,
            orElse: () =>
                ReceiptStatus.values[stIdx.clamp(
                  0,
                  ReceiptStatus.values.length - 1,
                )],
          )
        : ReceiptStatus.values[stIdx.clamp(0, ReceiptStatus.values.length - 1)];
    return PosReceiptModel(
      id: m['id'] as String,
      receiptNumber: m['receiptNumber'] as String,
      businessId: (m['businessId'] as String?) ?? 'biz_001',
      businessName: m['businessName'] as String?,
      branchId: m['branchId'] as String,
      branchName: (m['branchName'] as String?) ?? 'Main Branch',
      cashierName: (m['cashierName'] as String?) ?? 'Staff',
      cashierUserId: m['cashierUserId'] as String?,
      cashierEmployeeId: m['cashierEmployeeId'] as String?,
      customerId: m['customerId'] as String?,
      customerName: (m['customerName'] as String?) ?? 'Walk-In Customer',
      customerPhone: m['customerPhone'] as String?,
      items: (m['items'] as List? ?? [])
          .map((e) => ReceiptLineItem.fromMap(e as Map<String, dynamic>))
          .toList(),
      subtotal: CurrencyNeutralAdapter.readAmount(
        m,
        neutralKey: 'subtotal',
        legacyKeys: const ['subtotalUGX'],
      ),
      discountAmount: CurrencyNeutralAdapter.readAmount(
        m,
        neutralKey: 'discountAmount',
        legacyKeys: const ['discountUGX'],
      ),
      discountLabel: m['discountLabel'] as String?,
      taxRatePercent: (m['taxRatePercent'] as num?)?.toDouble() ?? 0,
      taxAmount: (m['taxAmount'] as num?)?.toDouble() ?? 0,
      taxInclusive: (m['taxInclusive'] as bool?) ?? false,
      finalTotal: CurrencyNeutralAdapter.readAmount(
        m,
        neutralKey: 'finalTotal',
        legacyKeys: const ['finalTotalUGX'],
      ),
      paymentMethod: resolvedPm,
      paymentTenders: (m['paymentTenders'] as List? ?? [])
          .map(
            (e) => PaymentTender.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      status: resolvedStatus,
      auditId: m['auditId'] as String?,
      receiptSignature: m['receiptSignature'] as String?,
      synced: (m['synced'] as bool?) ?? false,
      syncedAt: m['syncedAt'] != null
          ? DateTime.tryParse(m['syncedAt'].toString())
          : null,
      currencyCode: CurrencyNeutralAdapter.readCurrency(
        m,
        fallbackCurrency: fallbackCurrency,
      ),
      refundOfReceiptNumber: m['refundOfReceiptNumber'] as String?,
      createdAt: DateTime.parse(m['createdAt'] as String),
    );
  }
}

class CustomerModel {
  final String id;
  final String businessId;
  final String name;
  final String phone;
  double totalSpent;
  double creditBalance;
  int visitCount;
  DateTime lastVisitAt;
  String? preferredLanguage;
  String? preferredLocale;
  CustomerModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.name,
    required this.phone,
    double? totalSpent,
    double? totalSpentUGX,
    double? creditBalance,
    double? creditBalanceUGX,
    this.visitCount = 1,
    this.preferredLanguage,
    this.preferredLocale,
    required this.lastVisitAt,
  }) : totalSpent = totalSpent ?? totalSpentUGX ?? 0.0,
       creditBalance = creditBalance ?? creditBalanceUGX ?? 0.0;
  double get totalSpentUGX => totalSpent;
  set totalSpentUGX(double value) => totalSpent = value;
  double get creditBalanceUGX => creditBalance;
  set creditBalanceUGX(double value) => creditBalance = value;
  MoneyAmount totalSpentMoney(String currencyCode) =>
      MoneyAmount(amount: totalSpent, currencyCode: currencyCode);
  MoneyAmount creditBalanceMoney(String currencyCode) =>
      MoneyAmount(amount: creditBalance, currencyCode: currencyCode);
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'name': name,
    'phone': phone,
    'totalSpent': totalSpent,
    'totalSpentUGX': totalSpent,
    'creditBalance': creditBalance,
    'creditBalanceUGX': creditBalance,
    'visitCount': visitCount,
    'preferredLanguage': preferredLanguage,
    'preferredLocale': preferredLocale,
    'lastVisitAt': lastVisitAt.toIso8601String(),
  };
  factory CustomerModel.fromMap(Map<String, dynamic> m) => CustomerModel(
    id: m['id'] as String,
    businessId: (m['businessId'] as String?) ?? 'biz_001',
    name: m['name'] as String,
    phone: (m['phone'] as String?) ?? '',
    totalSpent: CurrencyNeutralAdapter.readAmount(
      m,
      neutralKey: 'totalSpent',
      legacyKeys: const ['totalSpentUGX'],
    ),
    creditBalance: CurrencyNeutralAdapter.readAmount(
      m,
      neutralKey: 'creditBalance',
      legacyKeys: const ['creditBalanceUGX'],
    ),
    visitCount: (m['visitCount'] as num?)?.toInt() ?? 1,
    preferredLanguage: m['preferredLanguage'] as String?,
    preferredLocale: m['preferredLocale'] as String?,
    lastVisitAt: m['lastVisitAt'] != null
        ? DateTime.parse(m['lastVisitAt'] as String)
        : DateTime.now(),
  );
}
