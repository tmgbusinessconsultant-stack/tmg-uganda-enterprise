class SupplierAccountStatus {
  static const String active = 'Active';
  static const String suspended = 'Suspended';
  static const String blocked = 'Blocked';

  static const List<String> all = [active, suspended, blocked];
}

class SupplierModel {
  final String id;
  final String supplierCode; // e.g. SUP-001
  final String businessId;
  final String branchId;
  final String name;
  final String phone;
  final String category;
  double totalPurchasedUGX;
  double totalPaidUGX;
  final DateTime createdAt;

  // Phase 1 Security & Identity Fields (NO plaintext PIN stored anywhere)
  final String pinHash;
  final String pinSalt;
  final bool mustChangePin;
  final String status; // Active / Suspended / Blocked
  final int failedAttempts;
  final DateTime? lockedUntil;
  final String? deviceId;

  SupplierModel({
    required this.id,
    this.supplierCode = 'SUP-001',
    this.businessId = 'biz_001',
    this.branchId = 'ALL',
    required this.name,
    this.phone = '',
    this.category = 'General Wholesale',
    this.totalPurchasedUGX = 0,
    this.totalPaidUGX = 0,
    DateTime? createdAt,
    this.pinHash = '',
    this.pinSalt = '',
    this.mustChangePin = true,
    this.status = SupplierAccountStatus.active,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.deviceId,
  }) : createdAt = createdAt ?? DateTime.now();

  double get balanceOwedUGX => (totalPurchasedUGX - totalPaidUGX).clamp(0, double.infinity);

  bool get hasPinConfigured => pinHash.isNotEmpty && pinSalt.isNotEmpty;

  SupplierModel copyWith({
    String? supplierCode,
    String? name,
    String? phone,
    String? category,
    double? totalPurchasedUGX,
    double? totalPaidUGX,
    String? pinHash,
    String? pinSalt,
    bool? mustChangePin,
    String? status,
    int? failedAttempts,
    DateTime? lockedUntil,
    bool clearLockout = false,
    String? deviceId,
  }) {
    return SupplierModel(
      id: id,
      supplierCode: supplierCode ?? this.supplierCode,
      businessId: businessId,
      branchId: branchId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      category: category ?? this.category,
      totalPurchasedUGX: totalPurchasedUGX ?? this.totalPurchasedUGX,
      totalPaidUGX: totalPaidUGX ?? this.totalPaidUGX,
      createdAt: createdAt,
      pinHash: pinHash ?? this.pinHash,
      pinSalt: pinSalt ?? this.pinSalt,
      mustChangePin: mustChangePin ?? this.mustChangePin,
      status: status ?? this.status,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: clearLockout ? null : (lockedUntil ?? this.lockedUntil),
      deviceId: deviceId ?? this.deviceId,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'supplierCode': supplierCode,
        'businessId': businessId,
        'branchId': branchId,
        'name': name,
        'phone': phone,
        'category': category,
        'totalPurchasedUGX': totalPurchasedUGX,
        'totalPaidUGX': totalPaidUGX,
        'createdAt': createdAt.toIso8601String(),
        'pinHash': pinHash,
        'pinSalt': pinSalt,
        'mustChangePin': mustChangePin,
        'status': status,
        'failedAttempts': failedAttempts,
        'lockedUntil': lockedUntil?.toIso8601String(),
        'deviceId': deviceId,
      };

  factory SupplierModel.fromMap(Map<String, dynamic> m) => SupplierModel(
        id: m['id'] as String,
        supplierCode: (m['supplierCode'] as String?) ?? 'SUP-001',
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        branchId: (m['branchId'] as String?) ?? 'ALL',
        name: (m['name'] as String?) ?? 'Supplier',
        phone: (m['phone'] as String?) ?? '',
        category: (m['category'] as String?) ?? 'General Wholesale',
        totalPurchasedUGX: (m['totalPurchasedUGX'] as num?)?.toDouble() ?? 0,
        totalPaidUGX: (m['totalPaidUGX'] as num?)?.toDouble() ?? 0,
        createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'] as String) : null,
        pinHash: (m['pinHash'] as String?) ?? '',
        pinSalt: (m['pinSalt'] as String?) ?? '',
        mustChangePin: (m['mustChangePin'] as bool?) ?? true,
        status: (m['status'] as String?) ?? SupplierAccountStatus.active,
        failedAttempts: (m['failedAttempts'] as num?)?.toInt() ?? 0,
        lockedUntil: m['lockedUntil'] != null ? DateTime.tryParse(m['lockedUntil'] as String) : null,
        deviceId: m['deviceId'] as String?,
      );
}
