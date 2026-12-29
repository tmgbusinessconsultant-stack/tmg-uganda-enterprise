/// TMG Intelligence Platform Blueprint v1.0 — Contract 1: Canonical Business Ontology
enum OntologyEntity {
  transaction('Transaction'),
  product('Product'),
  customer('Customer'),
  supplier('Supplier'),
  employee('Employee'),
  branch('Branch'),
  asset('Asset'),
  invoice('Invoice'),
  purchaseOrder('PurchaseOrder'),
  payment('Payment'),
  expense('Expense');

  final String canonicalName;
  const OntologyEntity(this.canonicalName);
}

enum CanonicalField {
  transactionDate(
    'TransactionDate',
    OntologyEntity.transaction,
    'Date & timestamp of economic event',
  ),
  revenue(
    'Revenue',
    OntologyEntity.transaction,
    'Recognized gross or net sales inflow',
  ),
  expense('Expense', OntologyEntity.expense, 'Operating expense outflow'),
  cogs(
    'COGS',
    OntologyEntity.transaction,
    'Direct cost of goods or services sold',
  ),
  tax(
    'Tax',
    OntologyEntity.transaction,
    'VAT, GST, WHT, or statutory tax amount',
  ),
  discount(
    'Discount',
    OntologyEntity.transaction,
    'Promotional or cashier price reduction',
  ),
  quantity(
    'Quantity',
    OntologyEntity.transaction,
    'Units sold, moved, or billed',
  ),
  product('Product', OntologyEntity.product, 'Canonical item or service title'),
  sku(
    'SKU',
    OntologyEntity.product,
    'Unique product code, barcode, or service SKU',
  ),
  category(
    'Category',
    OntologyEntity.product,
    'Product or expense classification',
  ),
  customer(
    'Customer',
    OntologyEntity.customer,
    'Buyer or account holder identifier/name',
  ),
  supplier(
    'Supplier',
    OntologyEntity.supplier,
    'Vendor or manufacturer identifier/name',
  ),
  employee(
    'Employee',
    OntologyEntity.employee,
    'Cashier, sales rep, or staff member',
  ),
  branch(
    'Branch',
    OntologyEntity.branch,
    'Outlet, store, warehouse, or cost center',
  ),
  asset(
    'Asset',
    OntologyEntity.asset,
    'Fixed asset code or equipment identifier',
  ),
  invoice(
    'Invoice',
    OntologyEntity.invoice,
    'Sales invoice or receipt reference number',
  ),
  purchaseOrder(
    'PurchaseOrder',
    OntologyEntity.purchaseOrder,
    'Procurement PO or requisition number',
  ),
  paymentMethod(
    'PaymentMethod',
    OntologyEntity.payment,
    'Cash, Card, Mobile Money, Bank Transfer, Credit',
  ),
  currencyCode(
    'CurrencyCode',
    OntologyEntity.transaction,
    'ISO 4217 currency code (QAR, UGX, USD, AED, SAR, KES)',
  );

  final String canonicalKey;
  final OntologyEntity primaryEntity;
  final String description;
  const CanonicalField(this.canonicalKey, this.primaryEntity, this.description);

  /// Built-in alias dictionary for SchemaInferenceEngine (never map directly to raw aliases)
  static const Map<CanonicalField, List<String>> standardAliases = {
    CanonicalField.transactionDate: [
      'date',
      'txn date',
      'inv dt',
      'invoice date',
      'created at',
      'timestamp',
      'posting date',
      'day',
    ],
    CanonicalField.revenue: [
      'revenue',
      'sales',
      'gross sales',
      'net sales',
      'amt',
      'amount',
      'total',
      'line total',
      'grand total',
      'turnover',
    ],
    CanonicalField.expense: [
      'expense',
      'expenses',
      'opex',
      'operating cost',
      'spend',
      'outflow',
      'overhead',
    ],
    CanonicalField.cogs: [
      'cogs',
      'cost',
      'unit cost',
      'cost price',
      'purchase price',
      'buying price',
      'direct cost',
    ],
    CanonicalField.tax: [
      'tax',
      'vat',
      'gst',
      'wht',
      'withholding',
      'output vat',
      'tax amount',
    ],
    CanonicalField.discount: [
      'discount',
      'disc',
      'rebate',
      'markdown',
      'promo',
    ],
    CanonicalField.quantity: [
      'qty',
      'quantity',
      'units',
      'units sold',
      'count',
      'volume',
      'pieces',
    ],
    CanonicalField.product: [
      'product',
      'prod desc',
      'item',
      'item name',
      'description',
      'service',
      'goods',
    ],
    CanonicalField.sku: [
      'sku',
      'barcode',
      'item code',
      'product code',
      'part no',
      'upc',
      'ean',
    ],
    CanonicalField.category: [
      'category',
      'dept',
      'department',
      'group',
      'type',
      'class',
    ],
    CanonicalField.customer: [
      'customer',
      'client',
      'buyer',
      'account',
      'customer name',
      'member',
    ],
    CanonicalField.supplier: [
      'supplier',
      'vendor',
      'manufacturer',
      'distributor',
      'creditor',
    ],
    CanonicalField.employee: [
      'employee',
      'staff',
      'cashier',
      'worker',
      'salesperson',
      'agent',
      'clerk',
    ],
    CanonicalField.branch: [
      'branch',
      'outlet',
      'store',
      'location',
      'warehouse',
      'site',
      'shop',
    ],
    CanonicalField.asset: [
      'asset',
      'asset code',
      'equipment',
      'machine',
      'vehicle',
      'fixed asset',
    ],
    CanonicalField.invoice: [
      'invoice',
      'inv no',
      'receipt',
      'receipt no',
      'bill no',
      'ref',
      'reference',
    ],
    CanonicalField.purchaseOrder: [
      'po',
      'po number',
      'purchase order',
      'lpo',
      'requisition',
    ],
    CanonicalField.paymentMethod: [
      'payment',
      'payment method',
      'pay mode',
      'tender',
      'channel',
      'tender type',
    ],
    CanonicalField.currencyCode: ['currency', 'curr', 'ccy', 'currency code'],
  };
}
