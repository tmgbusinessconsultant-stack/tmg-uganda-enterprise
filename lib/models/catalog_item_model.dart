class CatalogItemModel {
  final String id;
  final String businessId;
  final String branchId;
  final String name;
  final String category;
  final double costPriceUGX;
  final double sellingPriceUGX;
  final bool trackStock;
  int stockQty;
  int reorderLevel;
  int unitsSold;
  final String? supplierName;
  final String? supplierPhone;
  final String? barcode;
  final String? batchNumber;
  final DateTime? expiryDate;

  CatalogItemModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.branchId,
    required this.name,
    this.category = 'General',
    this.costPriceUGX = 0,
    required this.sellingPriceUGX,
    this.trackStock = true,
    this.stockQty = 0,
    this.reorderLevel = 10,
    this.unitsSold = 0,
    this.supplierName,
    this.supplierPhone,
    this.barcode,
    this.batchNumber,
    this.expiryDate,
  });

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
    if (trackStock) {
      stockQty += qty;
    }
  }
}
