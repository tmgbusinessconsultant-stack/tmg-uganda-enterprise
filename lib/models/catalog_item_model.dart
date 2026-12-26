enum ExpiryStatus {
  expired,
  within7Days,
  within30Days,
  within60Days,
  within90Days,
  safe,
}

class CatalogItemModel {
  final String id;
  final String businessId;
  final String branchId;
  final String name;
  final String category;
  final double costPriceUGX;
  final double sellingPriceUGX;
  final String currencyCode;
  final bool trackStock;
  int stockQty;
  int reorderLevel;
  int unitsSold;
  final String? supplierName;
  final String? supplierPhone;
  final String? barcode;
  final String? batchNumber;
  final DateTime? expiryDate;
  final String? description;
  final String? imageUrl;
  final bool isPublishedToMarketplace;
  final Map<String, dynamic> industryAttributes;
  CatalogItemModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.branchId,
    required this.name,
    this.category = 'General',
    this.costPriceUGX = 0,
    required this.sellingPriceUGX,
    this.currencyCode = 'USD',
    this.trackStock = true,
    this.stockQty = 0,
    this.reorderLevel = 10,
    this.unitsSold = 0,
    this.supplierName,
    this.supplierPhone,
    this.barcode,
    this.batchNumber,
    this.expiryDate,
    this.description,
    this.imageUrl,
    this.isPublishedToMarketplace = false,
    Map<String, dynamic>? industryAttributes,
  }) : industryAttributes = Map<String, dynamic>.unmodifiable(
         industryAttributes ?? const {},
       );
  double get unitProfitUGX => sellingPriceUGX - costPriceUGX;
  double get inventoryValueUGX => trackStock ? stockQty * costPriceUGX : 0;
  double get potentialRevenueUGX => trackStock ? stockQty * sellingPriceUGX : 0;
  double get potentialProfitUGX => trackStock ? stockQty * unitProfitUGX : 0;
  bool get isLowStock => trackStock && stockQty <= reorderLevel;
  bool get isOutOfStock => trackStock && stockQty <= 0;
  int? get daysUntilExpiry {
    if (expiryDate == null) return null;
    return expiryDate!.difference(DateTime.now()).inDays;
  }

  ExpiryStatus get expiryStatus {
    final days = daysUntilExpiry;
    if (days == null) return ExpiryStatus.safe;
    if (days <= 0) return ExpiryStatus.expired;
    if (days <= 7) return ExpiryStatus.within7Days;
    if (days <= 30) return ExpiryStatus.within30Days;
    if (days <= 60) return ExpiryStatus.within60Days;
    if (days <= 90) return ExpiryStatus.within90Days;
    return ExpiryStatus.safe;
  }

  String get expiryAlertLevel {
    final days = daysUntilExpiry;
    if (days == null) return 'NONE';
    if (days <= 1) return 'RED_1DAY';
    if (days <= 7) return 'YELLOW_7DAY';
    if (days <= 30) return 'INFO_30DAY';
    return 'OK';
  }

  String get inventoryStatus {
    if (!trackStock) return 'OPEN_SERVICE';
    if (isOutOfStock) return 'OUT_OF_STOCK';
    if (isLowStock) return 'LOW_STOCK';
    return 'GOOD';
  }

  bool canFulfill(int qty) => qty > 0 && (!trackStock || stockQty >= qty);

  bool tryReduceStock(int qty) {
    if (!canFulfill(qty)) return false;
    if (trackStock) {
      stockQty -= qty;
    }
    unitsSold += qty;
    return true;
  }

  void reduceStock(int qty) {
    if (qty <= 0) return;
    if (trackStock) {
      stockQty -= qty;
      if (stockQty < 0) stockQty = 0;
    }
    unitsSold += qty;
  }

  void increaseStock(int qty) {
    if (qty <= 0) return;
    if (trackStock) stockQty += qty;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'name': name,
    'category': category,
    'costPriceUGX': costPriceUGX,
    'sellingPriceUGX': sellingPriceUGX,
    'currencyCode': currencyCode,
    'trackStock': trackStock,
    'stockQty': stockQty,
    'reorderLevel': reorderLevel,
    'unitsSold': unitsSold,
    'supplierName': supplierName,
    'supplierPhone': supplierPhone,
    'barcode': barcode,
    'batchNumber': batchNumber,
    'expiryDate': expiryDate?.toIso8601String(),
    'description': description,
    'imageUrl': imageUrl,
    'isPublishedToMarketplace': isPublishedToMarketplace,
    if (industryAttributes.isNotEmpty)
      'industryAttributes': Map<String, dynamic>.from(industryAttributes),
  };
  factory CatalogItemModel.fromMap(Map<String, dynamic> m) => CatalogItemModel(
    id: (m['id'] as String?) ?? 'itm_0',
    businessId: (m['businessId'] as String?) ?? 'biz_001',
    branchId: (m['branchId'] as String?) ?? 'br_001',
    name: (m['name'] as String?) ?? '',
    category: (m['category'] as String?) ?? 'General',
    costPriceUGX: (m['costPriceUGX'] as num?)?.toDouble() ?? 0,
    sellingPriceUGX: (m['sellingPriceUGX'] as num?)?.toDouble() ?? 0,
    currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
    trackStock: (m['trackStock'] as bool?) ?? true,
    stockQty: (m['stockQty'] as num?)?.toInt() ?? 0,
    reorderLevel: (m['reorderLevel'] as num?)?.toInt() ?? 10,
    unitsSold: (m['unitsSold'] as num?)?.toInt() ?? 0,
    supplierName: m['supplierName'] as String?,
    supplierPhone: m['supplierPhone'] as String?,
    barcode: m['barcode'] as String?,
    batchNumber: m['batchNumber'] as String?,
    expiryDate: m['expiryDate'] != null
        ? DateTime.tryParse(m['expiryDate'] as String)
        : null,
    description: m['description'] as String?,
    imageUrl: m['imageUrl'] as String?,
    isPublishedToMarketplace: (m['isPublishedToMarketplace'] as bool?) ?? false,
    industryAttributes: m['industryAttributes'] is Map
        ? Map<String, dynamic>.from(m['industryAttributes'] as Map)
        : const {},
  );
}
