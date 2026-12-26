enum CustomerOrderStatus {
  pending,
  confirmed,
  preparing,
  outForDelivery,
  delivered,
  cancelled,
  refunded,
}

class CustomerMarketplaceAccount {
  final String customerId;
  final String fullName;
  final String email;
  final String phone;
  final String deliveryAddress;
  final String pinHash;
  final String pinSalt;
  final bool emailVerified;
  final DateTime? emailVerifiedAt;
  final String verificationCodeHash;
  final String verificationCodeSalt;
  final DateTime? verificationExpiresAt;
  final int failedVerificationAttempts;
  final DateTime createdAt;

  const CustomerMarketplaceAccount({
    required this.customerId,
    required this.fullName,
    required this.email,
    required this.phone,
    this.deliveryAddress = '',
    required this.pinHash,
    required this.pinSalt,
    this.emailVerified = false,
    this.emailVerifiedAt,
    this.verificationCodeHash = '',
    this.verificationCodeSalt = '',
    this.verificationExpiresAt,
    this.failedVerificationAttempts = 0,
    required this.createdAt,
  });

  CustomerMarketplaceAccount copyWith({
    String? deliveryAddress,
    bool? emailVerified,
    DateTime? emailVerifiedAt,
    String? verificationCodeHash,
    String? verificationCodeSalt,
    DateTime? verificationExpiresAt,
    int? failedVerificationAttempts,
  }) => CustomerMarketplaceAccount(
    customerId: customerId,
    fullName: fullName,
    email: email,
    phone: phone,
    deliveryAddress: deliveryAddress ?? this.deliveryAddress,
    pinHash: pinHash,
    pinSalt: pinSalt,
    emailVerified: emailVerified ?? this.emailVerified,
    emailVerifiedAt: emailVerifiedAt ?? this.emailVerifiedAt,
    verificationCodeHash: verificationCodeHash ?? this.verificationCodeHash,
    verificationCodeSalt: verificationCodeSalt ?? this.verificationCodeSalt,
    verificationExpiresAt: verificationExpiresAt ?? this.verificationExpiresAt,
    failedVerificationAttempts:
        failedVerificationAttempts ?? this.failedVerificationAttempts,
    createdAt: createdAt,
  );

  Map<String, dynamic> toMap() => {
    'customerId': customerId,
    'fullName': fullName,
    'email': email,
    'phone': phone,
    'deliveryAddress': deliveryAddress,
    'pinHash': pinHash,
    'pinSalt': pinSalt,
    'emailVerified': emailVerified,
    'emailVerifiedAt': ?emailVerifiedAt?.toIso8601String(),
    'verificationCodeHash': verificationCodeHash,
    'verificationCodeSalt': verificationCodeSalt,
    'verificationExpiresAt': ?verificationExpiresAt?.toIso8601String(),
    'failedVerificationAttempts': failedVerificationAttempts,
    'createdAt': createdAt.toIso8601String(),
  };

  factory CustomerMarketplaceAccount.fromMap(Map<String, dynamic> m) =>
      CustomerMarketplaceAccount(
        customerId: (m['customerId'] as String?) ?? '',
        fullName: (m['fullName'] as String?) ?? 'Customer',
        email: (m['email'] as String?) ?? '',
        phone: (m['phone'] as String?) ?? '',
        deliveryAddress: (m['deliveryAddress'] as String?) ?? '',
        pinHash: (m['pinHash'] as String?) ?? '',
        pinSalt: (m['pinSalt'] as String?) ?? '',
        emailVerified: (m['emailVerified'] as bool?) ?? false,
        emailVerifiedAt: m['emailVerifiedAt'] != null
            ? DateTime.tryParse(m['emailVerifiedAt'].toString())
            : null,
        verificationCodeHash: (m['verificationCodeHash'] as String?) ?? '',
        verificationCodeSalt: (m['verificationCodeSalt'] as String?) ?? '',
        verificationExpiresAt: m['verificationExpiresAt'] != null
            ? DateTime.tryParse(m['verificationExpiresAt'].toString())
            : null,
        failedVerificationAttempts:
            (m['failedVerificationAttempts'] as num?)?.toInt() ?? 0,
        createdAt:
            DateTime.tryParse((m['createdAt'] as String?) ?? '') ??
            DateTime.now(),
      );
}

class CustomerCartItem {
  final String businessId;
  final String branchId;
  final String itemId;
  final String itemName;
  final String? imageUrl;
  final int quantity;
  final double authoritativeUnitPrice;
  final String currencyCode;

  const CustomerCartItem({
    required this.businessId,
    required this.branchId,
    required this.itemId,
    required this.itemName,
    this.imageUrl,
    required this.quantity,
    required this.authoritativeUnitPrice,
    required this.currencyCode,
  });

  double get lineTotal => quantity * authoritativeUnitPrice;

  CustomerCartItem copyWith({int? quantity, double? authoritativeUnitPrice}) =>
      CustomerCartItem(
        businessId: businessId,
        branchId: branchId,
        itemId: itemId,
        itemName: itemName,
        imageUrl: imageUrl,
        quantity: quantity ?? this.quantity,
        authoritativeUnitPrice:
            authoritativeUnitPrice ?? this.authoritativeUnitPrice,
        currencyCode: currencyCode,
      );
}

class CustomerOrderLine {
  final String itemId;
  final String itemName;
  final String? imageUrl;
  final int quantity;
  final double unitPrice;

  const CustomerOrderLine({
    required this.itemId,
    required this.itemName,
    this.imageUrl,
    required this.quantity,
    required this.unitPrice,
  });

  double get lineTotal => quantity * unitPrice;

  Map<String, dynamic> toMap() => {
    'itemId': itemId,
    'itemName': itemName,
    if (imageUrl != null && imageUrl!.isNotEmpty) 'imageUrl': imageUrl,
    'quantity': quantity,
    'unitPrice': unitPrice,
  };

  factory CustomerOrderLine.fromMap(Map<String, dynamic> m) =>
      CustomerOrderLine(
        itemId: (m['itemId'] as String?) ?? '',
        itemName: (m['itemName'] as String?) ?? 'Item',
        imageUrl: m['imageUrl'] as String?,
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
        unitPrice: (m['unitPrice'] as num?)?.toDouble() ?? 0.0,
      );
}

class CustomerMarketplaceOrder {
  final String orderId;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final String businessId;
  final String branchId;
  final String currencyCode;
  final List<CustomerOrderLine> lines;
  final double subtotal;
  final double deliveryFee;
  final double totalAmount;
  final String paymentMethod;
  final bool paymentVerified;
  final CustomerOrderStatus status;
  final String? refundReason;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CustomerMarketplaceOrder({
    required this.orderId,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    required this.businessId,
    required this.branchId,
    required this.currencyCode,
    required this.lines,
    required this.subtotal,
    this.deliveryFee = 0.0,
    required this.totalAmount,
    required this.paymentMethod,
    this.paymentVerified = false,
    this.status = CustomerOrderStatus.pending,
    this.refundReason,
    required this.createdAt,
    required this.updatedAt,
  });

  CustomerMarketplaceOrder copyWith({
    CustomerOrderStatus? status,
    bool? paymentVerified,
    String? refundReason,
    DateTime? updatedAt,
  }) => CustomerMarketplaceOrder(
    orderId: orderId,
    customerId: customerId,
    customerName: customerName,
    customerPhone: customerPhone,
    deliveryAddress: deliveryAddress,
    businessId: businessId,
    branchId: branchId,
    currencyCode: currencyCode,
    lines: lines,
    subtotal: subtotal,
    deliveryFee: deliveryFee,
    totalAmount: totalAmount,
    paymentMethod: paymentMethod,
    paymentVerified: paymentVerified ?? this.paymentVerified,
    status: status ?? this.status,
    refundReason: refundReason ?? this.refundReason,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}
