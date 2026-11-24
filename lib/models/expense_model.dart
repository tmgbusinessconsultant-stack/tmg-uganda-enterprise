class ExpenseModel {
  final String id;
  final String businessId;
  final String branchId;
  final String category; // Rent, Salaries, Electricity, Water, Fuel, Internet, Maintenance, Custom
  final String description;
  final double amountUGX;
  final String currencyCode;
  final String receiptRef;
  final String paymentMethod; // Cash, MTN MoMo, Airtel Money, Bank
  final String recordedBy;
  final DateTime date;

  ExpenseModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.branchId,
    required this.category,
    required this.description,
    required this.amountUGX,
    this.currencyCode = 'UGX',
    this.receiptRef = '',
    this.paymentMethod = 'Cash',
    required this.recordedBy,
    DateTime? date,
  }) : date = date ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'branchId': branchId,
        'category': category,
        'description': description,
        'amountUGX': amountUGX,
        'currencyCode': currencyCode,
        'receiptRef': receiptRef,
        'paymentMethod': paymentMethod,
        'recordedBy': recordedBy,
        'date': date.toIso8601String(),
      };

  factory ExpenseModel.fromMap(Map<String, dynamic> m) => ExpenseModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        branchId: (m['branchId'] as String?) ?? 'br_001',
        category: (m['category'] as String?) ?? 'Custom',
        description: (m['description'] as String?) ?? '',
        amountUGX: (m['amountUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        receiptRef: (m['receiptRef'] as String?) ?? '',
        paymentMethod: (m['paymentMethod'] as String?) ?? 'Cash',
        recordedBy: (m['recordedBy'] as String?) ?? 'Owner',
        date: m['date'] != null ? DateTime.tryParse(m['date'] as String) : null,
      );
}
