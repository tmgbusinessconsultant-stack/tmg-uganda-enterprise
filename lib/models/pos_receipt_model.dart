import '../services/pos/pos_receipt_security_service.dart';
import 'business_audit_log.dart';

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

class ReceiptLineItem {
  final String itemId;
  final String name;
  final String category;
  final int quantity;
  final double unitPriceUGX;
  final String? batchNumber;
  final DateTime? expiryDate;
  final String? description;
  final String? imageUrl;

  const ReceiptLineItem({
    required this.itemId,
    required this.name,
    this.category = 'General',
    required this.quantity,
    required this.unitPriceUGX,
    this.batchNumber,
    this.expiryDate,
    this.description,
    this.imageUrl,
  });

  double get unitPrice => unitPriceUGX;
  double get lineTotalUGX => quantity * unitPriceUGX;
  double get lineTotal => lineTotalUGX;

  Map<String, dynamic> toMap() => {
    'itemId': itemId,
    'name': name,
    'category': category,
    'quantity': quantity,
    'unitPriceUGX': unitPriceUGX,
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
    unitPriceUGX: (m['unitPriceUGX'] as num).toDouble(),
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
  final double subtotalUGX;
  final double discountUGX;
  final String? discountLabel;
  final double taxRatePercent;
  final double taxAmount;
  final bool taxInclusive;
  final double finalTotalUGX;
  final PaymentMethod paymentMethod;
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
    required this.subtotalUGX,
    this.discountUGX = 0,
    this.discountLabel,
    this.taxRatePercent = 0,
    this.taxAmount = 0,
    this.taxInclusive = false,
    required this.finalTotalUGX,
    this.paymentMethod = PaymentMethod.cash,
    this.status = ReceiptStatus.completed,
    this.auditId,
    this.receiptSignature,
    this.synced = false,
    this.syncedAt,
    this.currencyCode = 'UGX',
    this.refundOfReceiptNumber,
    required this.createdAt,
  });

  double get subtotal => subtotalUGX;
  double get discountAmount => discountUGX;
  double get finalTotal => finalTotalUGX;
  bool get isCreditSale => paymentMethod == PaymentMethod.creditPayLater;
  bool get hasValidSignature =>
      PosReceiptSecurityService.verifyReceiptSignature(this);
  String get maskedCustomerPhone =>
      PosReceiptSecurityService.maskPhoneForReceipt(customerPhone);
  String get qrPassportUrl =>
      'https://tmg-render-backend.onrender.com/receipt/${Uri.encodeComponent(receiptNumber)}';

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
    subtotalUGX: subtotalUGX,
    discountUGX: discountUGX,
    discountLabel: discountLabel,
    taxRatePercent: taxRatePercent,
    taxAmount: taxAmount,
    taxInclusive: taxInclusive,
    finalTotalUGX: finalTotalUGX,
    paymentMethod: paymentMethod,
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
    'subtotalUGX': subtotalUGX,
    'discountUGX': discountUGX,
    'discountLabel': discountLabel,
    'taxRatePercent': taxRatePercent,
    'taxAmount': taxAmount,
    'taxInclusive': taxInclusive,
    'finalTotalUGX': finalTotalUGX,
    'paymentMethod': paymentMethod.index,
    'paymentMethodName': paymentMethod.name,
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
    String fallbackCurrency = 'UGX',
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
      subtotalUGX: (m['subtotalUGX'] as num).toDouble(),
      discountUGX: (m['discountUGX'] as num?)?.toDouble() ?? 0,
      discountLabel: m['discountLabel'] as String?,
      taxRatePercent: (m['taxRatePercent'] as num?)?.toDouble() ?? 0,
      taxAmount: (m['taxAmount'] as num?)?.toDouble() ?? 0,
      taxInclusive: (m['taxInclusive'] as bool?) ?? false,
      finalTotalUGX: (m['finalTotalUGX'] as num).toDouble(),
      paymentMethod: resolvedPm,
      status: resolvedStatus,
      auditId: m['auditId'] as String?,
      receiptSignature: m['receiptSignature'] as String?,
      synced: (m['synced'] as bool?) ?? false,
      syncedAt: m['syncedAt'] != null
          ? DateTime.tryParse(m['syncedAt'].toString())
          : null,
      currencyCode: resolveCurrency(m, fallbackCurrency),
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
  double totalSpentUGX;
  double creditBalanceUGX;
  int visitCount;
  DateTime lastVisitAt;
  String? preferredLanguage;
  String? preferredLocale;

  CustomerModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.name,
    required this.phone,
    this.totalSpentUGX = 0,
    this.creditBalanceUGX = 0,
    this.visitCount = 1,
    this.preferredLanguage,
    this.preferredLocale,
    required this.lastVisitAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'name': name,
    'phone': phone,
    'totalSpentUGX': totalSpentUGX,
    'creditBalanceUGX': creditBalanceUGX,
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
    totalSpentUGX: (m['totalSpentUGX'] as num?)?.toDouble() ?? 0,
    creditBalanceUGX: (m['creditBalanceUGX'] as num?)?.toDouble() ?? 0,
    visitCount: (m['visitCount'] as num?)?.toInt() ?? 1,
    preferredLanguage: m['preferredLanguage'] as String?,
    preferredLocale: m['preferredLocale'] as String?,
    lastVisitAt: m['lastVisitAt'] != null
        ? DateTime.parse(m['lastVisitAt'] as String)
        : DateTime.now(),
  );
}
