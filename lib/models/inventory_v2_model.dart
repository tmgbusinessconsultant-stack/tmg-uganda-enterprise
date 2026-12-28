class StockTransferModel {
  final String id;
  final String businessId;
  final String fromBranchId;
  final String fromBranchName;
  final String toBranchId;
  final String toBranchName;
  final String itemId;
  final String itemName;
  final int quantity;
  final String authorizedBy;
  final String note;
  final DateTime createdAt;

  StockTransferModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.fromBranchId,
    required this.fromBranchName,
    required this.toBranchId,
    required this.toBranchName,
    required this.itemId,
    required this.itemName,
    required this.quantity,
    required this.authorizedBy,
    this.note = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'fromBranchId': fromBranchId,
    'fromBranchName': fromBranchName,
    'toBranchId': toBranchId,
    'toBranchName': toBranchName,
    'itemId': itemId,
    'itemName': itemName,
    'quantity': quantity,
    'authorizedBy': authorizedBy,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory StockTransferModel.fromMap(Map<String, dynamic> m) =>
      StockTransferModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        fromBranchId: (m['fromBranchId'] as String?) ?? '',
        fromBranchName: (m['fromBranchName'] as String?) ?? 'Source Branch',
        toBranchId: (m['toBranchId'] as String?) ?? '',
        toBranchName: (m['toBranchName'] as String?) ?? 'Destination Branch',
        itemId: (m['itemId'] as String?) ?? '',
        itemName: (m['itemName'] as String?) ?? 'Item',
        quantity: (m['quantity'] as num?)?.toInt() ?? 0,
        authorizedBy: (m['authorizedBy'] as String?) ?? 'Owner',
        note: (m['note'] as String?) ?? '',
        createdAt: m['createdAt'] != null
            ? DateTime.tryParse(m['createdAt'] as String)
            : null,
      );
}

class SaleReturnModel {
  final String id;
  final String businessId;
  final String branchId;
  final String receiptId;
  final String receiptNumber;
  final String itemId;
  final String itemName;
  final int quantityReturned;
  final double refundAmountUGX;
  final String currencyCode;
  final bool isRestockable; // true = return to shelf stock; false = damaged/spoilage write-off
  final String reason;
  final String processedBy;
  final List<Map<String, dynamic>> refundTenders;
  final String operationId;
  final DateTime createdAt;

  SaleReturnModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.branchId,
    required this.receiptId,
    required this.receiptNumber,
    this.itemId = '',
    required this.itemName,
    required this.quantityReturned,
    required this.refundAmountUGX,
    this.currencyCode = 'USD',
    this.isRestockable = true,
    this.reason = '',
    required this.processedBy,
    this.refundTenders = const [],
    this.operationId = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'receiptId': receiptId,
    'receiptNumber': receiptNumber,
    'itemId': itemId,
    'itemName': itemName,
    'quantityReturned': quantityReturned,
    'refundAmountUGX': refundAmountUGX,
    'currencyCode': currencyCode,
    'isRestockable': isRestockable,
    'reason': reason,
    'processedBy': processedBy,
    'refundTenders': refundTenders,
    'operationId': operationId,
    'createdAt': createdAt.toIso8601String(),
  };

  factory SaleReturnModel.fromMap(Map<String, dynamic> m) => SaleReturnModel(
    id: m['id'] as String,
    businessId: (m['businessId'] as String?) ?? 'biz_001',
    branchId: (m['branchId'] as String?) ?? '',
    receiptId: (m['receiptId'] as String?) ?? '',
    receiptNumber: (m['receiptNumber'] as String?) ?? '',
    itemId: (m['itemId'] as String?) ?? '',
    itemName: (m['itemName'] as String?) ?? 'Item',
    quantityReturned: (m['quantityReturned'] as num?)?.toInt() ?? 0,
    refundAmountUGX: (m['refundAmountUGX'] as num?)?.toDouble() ?? 0,
    currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
    isRestockable: (m['isRestockable'] as bool?) ?? true,
    reason: (m['reason'] as String?) ?? '',
    processedBy: (m['processedBy'] as String?) ?? 'Staff',
    refundTenders: ((m['refundTenders'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(),
    operationId: (m['operationId'] as String?) ?? '',
    createdAt: m['createdAt'] != null
        ? DateTime.tryParse(m['createdAt'] as String)
        : null,
  );
}
