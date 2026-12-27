import 'dart:ui';

class SupplierOrderStatus {
  static const String pending = 'PENDING';
  static const String accepted = 'ACCEPTED';
  static const String preparing = 'PREPARING';
  static const String onTheWay = 'ON_THE_WAY';
  static const String delivered = 'DELIVERED';
  static const String declined = 'DECLINED';
  static const String disputed = 'DISPUTED';
  static const String cancelled = 'CANCELLED';

  static const List<String> all = [
    pending,
    accepted,
    preparing,
    onTheWay,
    delivered,
    declined,
    disputed,
    cancelled,
  ];

  static String label(String status) {
    switch (status) {
      case pending:
        return 'Pending';
      case accepted:
        return 'Accepted';
      case preparing:
        return 'Preparing';
      case onTheWay:
        return 'On The Way';
      case delivered:
        return 'Delivered';
      case declined:
        return 'Declined';
      case disputed:
        return 'Disputed';
      case cancelled:
        return 'Cancelled';
      default:
        return status;
    }
  }

  static Color color(String status) {
    switch (status) {
      case pending:
        return const Color(0xFFF59E0B);
      case accepted:
      case preparing:
        return const Color(0xFF3B82F6);
      case onTheWay:
      case delivered:
        return const Color(0xFF10B981);
      case declined:
      case disputed:
      case cancelled:
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF64748B);
    }
  }
}

class SupplierOrderPhotoValidator {
  static const int maxPhotosPerOrder = 5;
  static const int maxBytesPerPhoto = 5 * 1024 * 1024; // 5 MB

  static String? validateFileNameAndSize({
    required String fileName,
    int? sizeBytes,
    int existingCount = 0,
  }) {
    if (existingCount >= maxPhotosPerOrder) {
      return 'Maximum $maxPhotosPerOrder photos allowed per order.';
    }
    final lower = fileName.trim().toLowerCase();
    final isAllowedPhoto =
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.startsWith('data:image/jpeg') ||
        lower.startsWith('data:image/png');
    if (!isAllowedPhoto) {
      return 'Only photo allowed (JPG, PNG only). Videos are rejected.';
    }
    if (sizeBytes != null && sizeBytes > maxBytesPerPhoto) {
      return 'Photo exceeds 5 MB limit.';
    }
    return null;
  }
}

class OrderItem {
  final String name;
  final String? sku;
  final String? brand;
  final String? size;
  final String? imageUrl;
  final int qty;
  final String unit;
  final double expectedPrice;

  const OrderItem({
    required this.name,
    this.sku,
    this.brand,
    this.size,
    this.imageUrl,
    required this.qty,
    this.unit = 'pcs',
    required this.expectedPrice,
  });

  double get lineTotal => qty * expectedPrice;

  Map<String, dynamic> toMap() => {
    'name': name,
    if (sku != null && sku!.isNotEmpty) 'sku': sku,
    if (brand != null && brand!.isNotEmpty) 'brand': brand,
    if (size != null && size!.isNotEmpty) 'size': size,
    if (imageUrl != null && imageUrl!.isNotEmpty) 'imageUrl': imageUrl,
    'qty': qty,
    'unit': unit,
    'expectedPrice': expectedPrice,
  };

  factory OrderItem.fromMap(Map<String, dynamic> m) => OrderItem(
    name: (m['name'] as String?) ?? 'Item',
    sku: m['sku'] as String?,
    brand: m['brand'] as String?,
    size: m['size'] as String?,
    imageUrl: m['imageUrl'] as String?,
    qty: (m['qty'] as num?)?.toInt() ?? 1,
    unit: (m['unit'] as String?) ?? 'pcs',
    expectedPrice: (m['expectedPrice'] as num?)?.toDouble() ?? 0,
  );
}

class SupplierOrder {
  final String id; // e.g. TMG-1042
  final String companyId;
  final String supplierId;
  final String supplierName;
  final String branchId;
  final String branchName;

  // Inherited ONCE from CompanySettings at creation
  final String currencyCode;
  final String currencySymbol;

  final List<OrderItem> items;
  final List<String> bossPhotoUrls;
  final List<String> supplierPhotoUrls;

  final String note;
  final DateTime neededBy;
  final String paymentMethod; // COD / Credit / Paid / Mobile Money
  final String status;
  final double totalAmount;

  final DateTime createdAt;
  final DateTime updatedAt;

  // Phase 2 Manual Location Tracking fields
  final double? dropOffLat;
  final double? dropOffLng;
  final String dropOffLabel;
  final double? lastLat;
  final double? lastLng;
  final DateTime? lastLocationAt;

  final String? declineReason;
  final String? deliveryNote;
  final String handoverOtp;
  final String driverName;
  final String driverPhone;
  final String vehiclePlate;
  final double? acceptedAmount;
  final bool inventorySynced;
  final String? linkedPartnerJobId;
  final String? linkedDeliveryCompanyId;
  final List<String> timeline;

  const SupplierOrder({
    required this.id,
    required this.companyId,
    required this.supplierId,
    required this.supplierName,
    required this.branchId,
    required this.branchName,
    required this.currencyCode,
    required this.currencySymbol,
    required this.items,
    this.bossPhotoUrls = const [],
    this.supplierPhotoUrls = const [],
    this.note = '',
    required this.neededBy,
    this.paymentMethod = 'COD',
    this.status = SupplierOrderStatus.pending,
    required this.totalAmount,
    required this.createdAt,
    required this.updatedAt,
    this.dropOffLat,
    this.dropOffLng,
    this.dropOffLabel = '',
    this.lastLat,
    this.lastLng,
    this.lastLocationAt,
    this.declineReason,
    this.deliveryNote,
    this.handoverOtp = '',
    this.driverName = '',
    this.driverPhone = '',
    this.vehiclePlate = '',
    this.acceptedAmount,
    this.inventorySynced = false,
    this.linkedPartnerJobId,
    this.linkedDeliveryCompanyId,
    this.timeline = const [],
  });

  bool get isTrackingAllowed => status == SupplierOrderStatus.onTheWay;

  SupplierOrder copyWith({
    String? status,
    List<String>? bossPhotoUrls,
    List<String>? supplierPhotoUrls,
    double? lastLat,
    double? lastLng,
    DateTime? lastLocationAt,
    bool clearLocation = false,
    String? declineReason,
    String? deliveryNote,
    String? handoverOtp,
    String? driverName,
    String? driverPhone,
    String? vehiclePlate,
    double? acceptedAmount,
    bool? inventorySynced,
    String? linkedPartnerJobId,
    String? linkedDeliveryCompanyId,
    List<String>? timeline,
    DateTime? updatedAt,
  }) {
    return SupplierOrder(
      id: id,
      companyId: companyId,
      supplierId: supplierId,
      supplierName: supplierName,
      branchId: branchId,
      branchName: branchName,
      currencyCode: currencyCode,
      currencySymbol: currencySymbol,
      items: items,
      bossPhotoUrls: bossPhotoUrls ?? this.bossPhotoUrls,
      supplierPhotoUrls: supplierPhotoUrls ?? this.supplierPhotoUrls,
      note: note,
      neededBy: neededBy,
      paymentMethod: paymentMethod,
      status: status ?? this.status,
      totalAmount: totalAmount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      dropOffLat: dropOffLat,
      dropOffLng: dropOffLng,
      dropOffLabel: dropOffLabel,
      lastLat: clearLocation ? null : (lastLat ?? this.lastLat),
      lastLng: clearLocation ? null : (lastLng ?? this.lastLng),
      lastLocationAt: clearLocation
          ? null
          : (lastLocationAt ?? this.lastLocationAt),
      declineReason: declineReason ?? this.declineReason,
      deliveryNote: deliveryNote ?? this.deliveryNote,
      handoverOtp: handoverOtp ?? this.handoverOtp,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      vehiclePlate: vehiclePlate ?? this.vehiclePlate,
      acceptedAmount: acceptedAmount ?? this.acceptedAmount,
      inventorySynced: inventorySynced ?? this.inventorySynced,
      linkedPartnerJobId: linkedPartnerJobId ?? this.linkedPartnerJobId,
      linkedDeliveryCompanyId:
          linkedDeliveryCompanyId ?? this.linkedDeliveryCompanyId,
      timeline: timeline ?? this.timeline,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'companyId': companyId,
    'supplierId': supplierId,
    'supplierName': supplierName,
    'branchId': branchId,
    'branchName': branchName,
    'currencyCode': currencyCode,
    'currencySymbol': currencySymbol,
    'items': items.map((e) => e.toMap()).toList(),
    'bossPhotoUrls': bossPhotoUrls,
    'supplierPhotoUrls': supplierPhotoUrls,
    'note': note,
    'neededBy': neededBy.toIso8601String(),
    'paymentMethod': paymentMethod,
    'status': status,
    'totalAmount': totalAmount,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'dropOffLat': dropOffLat,
    'dropOffLng': dropOffLng,
    'dropOffLabel': dropOffLabel,
    'lastLat': lastLat,
    'lastLng': lastLng,
    'lastLocationAt': lastLocationAt?.toIso8601String(),
    'declineReason': declineReason,
    'deliveryNote': deliveryNote,
    'handoverOtp': handoverOtp,
    'driverName': driverName,
    'driverPhone': driverPhone,
    'vehiclePlate': vehiclePlate,
    'acceptedAmount': acceptedAmount,
    'inventorySynced': inventorySynced,
    'linkedPartnerJobId': linkedPartnerJobId,
    'linkedDeliveryCompanyId': linkedDeliveryCompanyId,
    'timeline': timeline,
  };

  factory SupplierOrder.fromMap(Map<String, dynamic> m) => SupplierOrder(
    id: (m['id'] as String?) ?? 'TMG-1001',
    companyId: (m['companyId'] as String?) ?? 'biz_001',
    supplierId: (m['supplierId'] as String?) ?? '',
    supplierName: (m['supplierName'] as String?) ?? 'Supplier',
    branchId: (m['branchId'] as String?) ?? 'br_1',
    branchName: (m['branchName'] as String?) ?? 'Main Branch',
    currencyCode: (m['currencyCode'] as String?) ?? 'USD',
    currencySymbol: (m['currencySymbol'] as String?) ?? 'USD',
    items: ((m['items'] as List?) ?? const [])
        .map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList(),
    bossPhotoUrls: List<String>.from((m['bossPhotoUrls'] as List?) ?? const []),
    supplierPhotoUrls: List<String>.from(
      (m['supplierPhotoUrls'] as List?) ?? const [],
    ),
    note: (m['note'] as String?) ?? '',
    neededBy:
        DateTime.tryParse(m['neededBy'] as String? ?? '') ??
        DateTime.now().add(const Duration(days: 1)),
    paymentMethod: (m['paymentMethod'] as String?) ?? 'COD',
    status: (m['status'] as String?) ?? SupplierOrderStatus.pending,
    totalAmount: (m['totalAmount'] as num?)?.toDouble() ?? 0,
    createdAt:
        DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt:
        DateTime.tryParse(m['updatedAt'] as String? ?? '') ?? DateTime.now(),
    dropOffLat: (m['dropOffLat'] as num?)?.toDouble(),
    dropOffLng: (m['dropOffLng'] as num?)?.toDouble(),
    dropOffLabel: (m['dropOffLabel'] as String?) ?? '',
    lastLat: (m['lastLat'] as num?)?.toDouble(),
    lastLng: (m['lastLng'] as num?)?.toDouble(),
    lastLocationAt: m['lastLocationAt'] != null
        ? DateTime.tryParse(m['lastLocationAt'] as String)
        : null,
    declineReason: m['declineReason'] as String?,
    deliveryNote: m['deliveryNote'] as String?,
    handoverOtp: (m['handoverOtp'] as String?) ?? '',
    driverName: (m['driverName'] as String?) ?? '',
    driverPhone: (m['driverPhone'] as String?) ?? '',
    vehiclePlate: (m['vehiclePlate'] as String?) ?? '',
    acceptedAmount: (m['acceptedAmount'] as num?)?.toDouble(),
    inventorySynced: (m['inventorySynced'] as bool?) ?? false,
    linkedPartnerJobId: m['linkedPartnerJobId'] as String?,
    linkedDeliveryCompanyId: m['linkedDeliveryCompanyId'] as String?,
    timeline: List<String>.from((m['timeline'] as List?) ?? const []),
  );
}
