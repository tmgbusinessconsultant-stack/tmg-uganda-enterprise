class RentalUnitModel {
  final String id;
  final String businessId;
  final String propertyName;
  final String unitNumber;
  final double monthlyRentUGX;
  final String currencyCode;
  String tenantName;
  String tenantPhone;
  double totalBilledUGX;
  double totalPaidUGX;
  final DateTime createdAt;

  RentalUnitModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.propertyName,
    required this.unitNumber,
    required this.monthlyRentUGX,
    this.currencyCode = 'USD',
    this.tenantName = '',
    this.tenantPhone = '',
    double? totalBilledUGX,
    this.totalPaidUGX = 0,
    DateTime? createdAt,
  })  : totalBilledUGX = totalBilledUGX ?? (tenantName.trim().isNotEmpty ? monthlyRentUGX : 0),
        createdAt = createdAt ?? DateTime.now();

  bool get isOccupied => tenantName.trim().isNotEmpty;
  double get arrearsUGX => (totalBilledUGX - totalPaidUGX).clamp(0, double.infinity);

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'propertyName': propertyName,
        'unitNumber': unitNumber,
        'monthlyRentUGX': monthlyRentUGX,
        'currencyCode': currencyCode,
        'tenantName': tenantName,
        'tenantPhone': tenantPhone,
        'totalBilledUGX': totalBilledUGX,
        'totalPaidUGX': totalPaidUGX,
        'createdAt': createdAt.toIso8601String(),
      };

  factory RentalUnitModel.fromMap(Map<String, dynamic> m) => RentalUnitModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        propertyName: (m['propertyName'] as String?) ?? 'Property',
        unitNumber: (m['unitNumber'] as String?) ?? 'Unit 1',
        monthlyRentUGX: (m['monthlyRentUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        tenantName: (m['tenantName'] as String?) ?? '',
        tenantPhone: (m['tenantPhone'] as String?) ?? '',
        totalBilledUGX: (m['totalBilledUGX'] as num?)?.toDouble() ?? 0,
        totalPaidUGX: (m['totalPaidUGX'] as num?)?.toDouble() ?? 0,
        createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'] as String) : null,
      );
}

class RentPaymentModel {
  final String id;
  final String businessId;
  final String unitId;
  final String unitLabel;
  final String tenantName;
  final String periodLabel;
  final double amountUGX;
  final String currencyCode;
  final String paymentMethod;
  final DateTime paidAt;

  RentPaymentModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.unitId,
    required this.unitLabel,
    required this.tenantName,
    required this.periodLabel,
    required this.amountUGX,
    this.currencyCode = 'USD',
    this.paymentMethod = 'MTN MoMo',
    DateTime? paidAt,
  }) : paidAt = paidAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'unitId': unitId,
        'unitLabel': unitLabel,
        'tenantName': tenantName,
        'periodLabel': periodLabel,
        'amountUGX': amountUGX,
        'currencyCode': currencyCode,
        'paymentMethod': paymentMethod,
        'paidAt': paidAt.toIso8601String(),
      };

  factory RentPaymentModel.fromMap(Map<String, dynamic> m) => RentPaymentModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        unitId: (m['unitId'] as String?) ?? '',
        unitLabel: (m['unitLabel'] as String?) ?? '',
        tenantName: (m['tenantName'] as String?) ?? '',
        periodLabel: (m['periodLabel'] as String?) ?? '',
        amountUGX: (m['amountUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        paymentMethod: (m['paymentMethod'] as String?) ?? 'MTN MoMo',
        paidAt: m['paidAt'] != null ? DateTime.tryParse(m['paidAt'] as String) : null,
      );
}
