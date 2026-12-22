import '../../../models/supplier_order.dart';
import '../services/marketplace_rfq_policy.dart';

class MarketplaceQuotationLineItem {
  final String productId;
  final String productName;
  final int quantity;
  final String unitLabel;
  final double unitPrice;

  const MarketplaceQuotationLineItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    this.unitLabel = 'unit',
    required this.unitPrice,
  });

  double get lineTotal => quantity * unitPrice;

  OrderItem toOrderItem() => OrderItem(
        name: productName,
        qty: quantity,
        unit: unitLabel,
        expectedPrice: unitPrice,
      );

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'productName': productName,
        'quantity': quantity,
        'unitLabel': unitLabel,
        'unitPrice': unitPrice,
        'lineTotal': lineTotal,
      };

  factory MarketplaceQuotationLineItem.fromMap(Map<String, dynamic> m) {
    return MarketplaceQuotationLineItem(
      productId: (m['productId'] ?? '').toString(),
      productName: (m['productName'] ?? 'Item').toString(),
      quantity: (m['quantity'] as num?)?.toInt() ?? 1,
      unitLabel: (m['unitLabel'] ?? 'unit').toString(),
      unitPrice: (m['unitPrice'] as num?)?.toDouble() ?? 0,
    );
  }
}

class MarketplaceQuotation {
  final String quotationId;
  final String rfqId;
  final int revisionNumber;
  final String sellerBusinessId;
  final String sellerName;
  final String buyerBusinessId;
  final String buyerUid;
  final String buyerName;
  final String currencyCode;
  final List<MarketplaceQuotationLineItem> lineItems;
  final double subtotal;
  final double taxAmount;
  final double deliveryFee;
  final double totalAmount;
  final String paymentTerms;
  final String deliveryTerms;
  final String notes;
  final String status;
  final DateTime validUntil;
  final DateTime createdAt;
  final String issuedByUid;

  const MarketplaceQuotation({
    required this.quotationId,
    required this.rfqId,
    this.revisionNumber = 1,
    required this.sellerBusinessId,
    required this.sellerName,
    this.buyerBusinessId = '',
    this.buyerUid = '',
    this.buyerName = 'Marketplace Buyer',
    required this.currencyCode,
    required this.lineItems,
    required this.subtotal,
    this.taxAmount = 0,
    this.deliveryFee = 0,
    required this.totalAmount,
    this.paymentTerms = 'Due on Delivery',
    this.deliveryTerms = 'Standard Delivery',
    this.notes = '',
    this.status = MarketplaceRfqPolicy.statusQuoted,
    required this.validUntil,
    required this.createdAt,
    this.issuedByUid = '',
  });

  bool get isExpired => DateTime.now().toUtc().isAfter(validUntil.toUtc());

  String? validateCommercialIntegrity() {
    if (quotationId.trim().isEmpty || rfqId.trim().isEmpty) {
      return 'Quotation and RFQ identifiers are required.';
    }
    if (sellerBusinessId.trim().isEmpty) {
      return 'Seller business identifier is required.';
    }
    if (lineItems.isEmpty) {
      return 'Quotation must include at least one line item.';
    }
    for (final line in lineItems) {
      if (line.productName.trim().isEmpty || line.quantity <= 0 || line.unitPrice < 0) {
        return 'Invalid line item quantity or unit price in quotation.';
      }
    }
    if (taxAmount < 0 || deliveryFee < 0) {
      return 'Tax and delivery fee cannot be negative.';
    }
    final computedSubtotal = lineItems.fold<double>(0, (s, l) => s + l.lineTotal);
    if ((computedSubtotal - subtotal).abs() > 0.01) {
      return 'Quotation subtotal does not match line items.';
    }
    final computedTotal = computedSubtotal + taxAmount + deliveryFee;
    if ((computedTotal - totalAmount).abs() > 0.01) {
      return 'Quotation total does not match subtotal + tax + delivery.';
    }
    return null;
  }

  MarketplaceQuotation copyWith({String? status}) {
    return MarketplaceQuotation(
      quotationId: quotationId,
      rfqId: rfqId,
      revisionNumber: revisionNumber,
      sellerBusinessId: sellerBusinessId,
      sellerName: sellerName,
      buyerBusinessId: buyerBusinessId,
      buyerUid: buyerUid,
      buyerName: buyerName,
      currencyCode: currencyCode,
      lineItems: lineItems,
      subtotal: subtotal,
      taxAmount: taxAmount,
      deliveryFee: deliveryFee,
      totalAmount: totalAmount,
      paymentTerms: paymentTerms,
      deliveryTerms: deliveryTerms,
      notes: notes,
      status: status ?? this.status,
      validUntil: validUntil,
      createdAt: createdAt,
      issuedByUid: issuedByUid,
    );
  }

  Map<String, dynamic> toMap() => {
        'quotationId': quotationId,
        'rfqId': rfqId,
        'revisionNumber': revisionNumber,
        'sellerBusinessId': sellerBusinessId,
        'sellerName': sellerName,
        'buyerBusinessId': buyerBusinessId,
        'buyerUid': buyerUid,
        'buyerName': buyerName,
        'currencyCode': currencyCode,
        'lineItems': lineItems.map((l) => l.toMap()).toList(),
        'subtotal': subtotal,
        'taxAmount': taxAmount,
        'deliveryFee': deliveryFee,
        'totalAmount': totalAmount,
        'paymentTerms': paymentTerms,
        'deliveryTerms': deliveryTerms,
        'notes': notes,
        'status': status,
        'validUntilUtc': validUntil.toUtc().toIso8601String(),
        'createdAtUtc': createdAt.toUtc().toIso8601String(),
        'issuedByUid': issuedByUid,
      };

  factory MarketplaceQuotation.fromMap(String id, Map<String, dynamic> m) {
    final items = (m['lineItems'] is List)
        ? (m['lineItems'] as List)
            .whereType<Map>()
            .map((e) => MarketplaceQuotationLineItem.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : <MarketplaceQuotationLineItem>[];
    return MarketplaceQuotation(
      quotationId: (m['quotationId'] ?? id).toString(),
      rfqId: (m['rfqId'] ?? '').toString(),
      revisionNumber: (m['revisionNumber'] as num?)?.toInt() ?? 1,
      sellerBusinessId: (m['sellerBusinessId'] ?? '').toString(),
      sellerName: (m['sellerName'] ?? 'Verified Seller').toString(),
      buyerBusinessId: (m['buyerBusinessId'] ?? '').toString(),
      buyerUid: (m['buyerUid'] ?? '').toString(),
      buyerName: (m['buyerName'] ?? 'Marketplace Buyer').toString(),
      currencyCode: (m['currencyCode'] ?? 'UGX').toString(),
      lineItems: items,
      subtotal: (m['subtotal'] as num?)?.toDouble() ?? 0,
      taxAmount: (m['taxAmount'] as num?)?.toDouble() ?? 0,
      deliveryFee: (m['deliveryFee'] as num?)?.toDouble() ?? 0,
      totalAmount: (m['totalAmount'] as num?)?.toDouble() ?? 0,
      paymentTerms: (m['paymentTerms'] ?? 'Due on Delivery').toString(),
      deliveryTerms: (m['deliveryTerms'] ?? 'Standard Delivery').toString(),
      notes: (m['notes'] ?? '').toString(),
      status: (m['status'] ?? MarketplaceRfqPolicy.statusQuoted).toString(),
      validUntil: DateTime.tryParse((m['validUntilUtc'] ?? '').toString()) ??
          DateTime.now().add(const Duration(days: 7)),
      createdAt: DateTime.tryParse((m['createdAtUtc'] ?? '').toString()) ??
          DateTime.now(),
      issuedByUid: (m['issuedByUid'] ?? '').toString(),
    );
  }
}
