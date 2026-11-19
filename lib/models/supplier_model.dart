class SupplierModel {
  final String id;
  final String businessId;
  final String branchId;
  final String name;
  final String phone;
  final String category;
  double totalPurchasedUGX;
  double totalPaidUGX;
  final DateTime createdAt;

  SupplierModel({
    required this.id,
    this.businessId = 'biz_001',
    this.branchId = 'ALL',
    required this.name,
    this.phone = '',
    this.category = 'General Wholesale',
    this.totalPurchasedUGX = 0,
    this.totalPaidUGX = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  double get balanceOwedUGX => (totalPurchasedUGX - totalPaidUGX).clamp(0, double.infinity);

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'branchId': branchId,
        'name': name,
        'phone': phone,
        'category': category,
        'totalPurchasedUGX': totalPurchasedUGX,
        'totalPaidUGX': totalPaidUGX,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SupplierModel.fromMap(Map<String, dynamic> m) => SupplierModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        branchId: (m['branchId'] as String?) ?? 'ALL',
        name: (m['name'] as String?) ?? 'Supplier',
        phone: (m['phone'] as String?) ?? '',
        category: (m['category'] as String?) ?? 'General Wholesale',
        totalPurchasedUGX: (m['totalPurchasedUGX'] as num?)?.toDouble() ?? 0,
        totalPaidUGX: (m['totalPaidUGX'] as num?)?.toDouble() ?? 0,
        createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'] as String) : null,
      );
}
