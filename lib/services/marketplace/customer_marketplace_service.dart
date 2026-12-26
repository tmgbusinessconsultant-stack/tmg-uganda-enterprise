import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/customer_marketplace_models.dart';
import '../auth/supplier_auth_service.dart';

class CustomerMarketplaceCheckoutResult {
  final bool success;
  final String? error;
  final CustomerMarketplaceOrder? order;

  const CustomerMarketplaceCheckoutResult({
    required this.success,
    this.error,
    this.order,
  });
}

class CustomerMarketplaceService {
  final Map<String, CustomerMarketplaceAccount> _accountsById = {};
  final Map<String, String> _accountIdByEmail = {};
  final Map<String, List<CustomerCartItem>> _cartsByCustomerId = {};
  final List<CustomerMarketplaceOrder> _orders = [];
  final Map<String, CustomerMarketplaceOrder> _ordersByIdempotencyKey = {};
  int _orderSeq = 1000;

  List<CustomerMarketplaceAccount> get accounts =>
      List.unmodifiable(_accountsById.values);

  List<CustomerMarketplaceOrder> ordersForCustomer(String customerId) =>
      _orders.where((o) => o.customerId == customerId).toList(growable: false);

  List<CustomerMarketplaceOrder> ordersForBusiness(String businessId) =>
      _orders.where((o) => o.businessId == businessId).toList(growable: false);

  List<CustomerCartItem> cartForCustomer(String customerId) =>
      List.unmodifiable(_cartsByCustomerId[customerId] ?? const []);

  ({String? error, CustomerMarketplaceAccount? account}) registerCustomer({
    required String fullName,
    required String email,
    required String phone,
    required String plainPin,
    String deliveryAddress = '',
  }) {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanPhone = phone.trim();
    if (cleanName.length < 2) {
      return (error: 'Full name is required.', account: null);
    }
    if (!cleanEmail.contains('@') || cleanEmail.length < 5) {
      return (error: 'Valid email address is required.', account: null);
    }
    if (_accountIdByEmail.containsKey(cleanEmail)) {
      return (
        error: 'An account with this email already exists.',
        account: null,
      );
    }
    final pinErr = SupplierAuthService.validateNewPin(
      plainPin,
      supplierPhone: cleanPhone,
    );
    if (pinErr != null) {
      return (error: pinErr, account: null);
    }
    final salt = SupplierAuthService.generateSalt();
    final hash = SupplierAuthService.hashPin(plainPin, salt);
    final id =
        'cust_${DateTime.now().microsecondsSinceEpoch}_${_accountsById.length}';
    final account = CustomerMarketplaceAccount(
      customerId: id,
      fullName: cleanName,
      email: cleanEmail,
      phone: cleanPhone,
      deliveryAddress: deliveryAddress.trim(),
      pinHash: hash,
      pinSalt: salt,
      createdAt: DateTime.now(),
    );
    _accountsById[id] = account;
    _accountIdByEmail[cleanEmail] = id;
    return (error: null, account: account);
  }

  CustomerMarketplaceAccount? authenticateCustomer({
    required String email,
    required String plainPin,
  }) {
    final id = _accountIdByEmail[email.trim().toLowerCase()];
    if (id == null) return null;
    final acc = _accountsById[id];
    if (acc == null) return null;
    final ok = SupplierAuthService.verifyPin(
      plainPin: plainPin,
      storedHash: acc.pinHash,
      storedSalt: acc.pinSalt,
    );
    return ok ? acc : null;
  }

  List<CatalogItemModel> discoverPublicListings({
    required List<BusinessModel> businesses,
    required List<CatalogItemModel> catalogItems,
    String query = '',
    String category = 'ALL',
  }) {
    final activeBizMap = {for (final b in businesses) b.id: b};
    final q = query.trim().toLowerCase();
    final cat = category.trim().toLowerCase();
    return catalogItems
        .where((item) {
          if (!item.isPublishedToMarketplace) return false;
          final biz = activeBizMap[item.businessId];
          if (biz == null || biz.isBlocked) return false;
          if (item.trackStock && item.stockQty <= 0) return false;
          if (cat != 'all' &&
              cat.isNotEmpty &&
              item.category.trim().toLowerCase() != cat) {
            return false;
          }
          if (q.isNotEmpty &&
              !item.name.toLowerCase().contains(q) &&
              !item.category.toLowerCase().contains(q) &&
              !biz.businessName.toLowerCase().contains(q)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  String? addToCustomerCart({
    required String customerId,
    required BusinessModel business,
    required CatalogItemModel item,
    required int quantity,
  }) {
    if (!_accountsById.containsKey(customerId)) {
      return 'Customer account not found.';
    }
    if (!item.isPublishedToMarketplace || business.isBlocked) {
      return 'This product is not available on the public marketplace.';
    }
    if (quantity <= 0) {
      return 'Quantity must be at least 1.';
    }
    final list = _cartsByCustomerId.putIfAbsent(customerId, () => []);
    if (list.isNotEmpty && list.first.businessId != business.id) {
      return 'Cart already has items from another seller. Checkout or clear cart first.';
    }
    final existingIdx = list.indexWhere((c) => c.itemId == item.id);
    final totalRequested =
        (existingIdx == -1 ? 0 : list[existingIdx].quantity) + quantity;
    if (!item.canFulfill(totalRequested)) {
      return 'Insufficient stock for ${item.name} (available: ${item.stockQty}).';
    }
    final entry = CustomerCartItem(
      businessId: business.id,
      branchId: item.branchId == 'ALL' && business.branches.isNotEmpty
          ? business.branches.first.id
          : item.branchId,
      itemId: item.id,
      itemName: item.name,
      imageUrl: item.imageUrl,
      quantity: totalRequested,
      authoritativeUnitPrice: item.sellingPriceUGX,
      currencyCode: business.currencyCode,
    );
    if (existingIdx == -1) {
      list.add(entry);
    } else {
      list[existingIdx] = entry;
    }
    return null;
  }

  void clearCustomerCart(String customerId) {
    _cartsByCustomerId.remove(customerId);
  }

  CustomerMarketplaceCheckoutResult checkoutCustomerOrder({
    required String customerId,
    required BusinessModel business,
    required List<CatalogItemModel> catalogItems,
    required String deliveryAddress,
    String paymentMethod = 'MTN MoMo',
    bool paymentVerified = true,
    double deliveryFee = 0.0,
    String? idempotencyKey,
  }) {
    final cleanIdem = idempotencyKey?.trim() ?? '';
    if (cleanIdem.isNotEmpty &&
        _ordersByIdempotencyKey.containsKey(cleanIdem)) {
      return CustomerMarketplaceCheckoutResult(
        success: true,
        order: _ordersByIdempotencyKey[cleanIdem],
      );
    }
    final customer = _accountsById[customerId];
    if (customer == null) {
      return const CustomerMarketplaceCheckoutResult(
        success: false,
        error: 'Customer authentication required.',
      );
    }
    final cartItems = _cartsByCustomerId[customerId] ?? const [];
    if (cartItems.isEmpty) {
      return const CustomerMarketplaceCheckoutResult(
        success: false,
        error: 'Customer cart is empty.',
      );
    }
    if (business.isBlocked) {
      return const CustomerMarketplaceCheckoutResult(
        success: false,
        error: 'Seller storefront is currently unavailable.',
      );
    }
    final cleanAddress = deliveryAddress.trim().isNotEmpty
        ? deliveryAddress.trim()
        : customer.deliveryAddress;
    if (cleanAddress.isEmpty) {
      return const CustomerMarketplaceCheckoutResult(
        success: false,
        error: 'Delivery address is required.',
      );
    }

    // Re-resolve authoritative live catalog items & prices at checkout time
    final itemById = {
      for (final i in catalogItems)
        if (i.businessId == business.id) i.id: i,
    };
    final resolvedLines = <CustomerOrderLine>[];
    double authoritativeSubtotal = 0.0;

    for (final ci in cartItems) {
      final liveItem = itemById[ci.itemId];
      if (liveItem == null || !liveItem.isPublishedToMarketplace) {
        return CustomerMarketplaceCheckoutResult(
          success: false,
          error: '${ci.itemName} is no longer available.',
        );
      }
      if (!liveItem.canFulfill(ci.quantity)) {
        return CustomerMarketplaceCheckoutResult(
          success: false,
          error:
              'Insufficient stock for ${liveItem.name}: requested ${ci.quantity}, available ${liveItem.stockQty}.',
        );
      }
      final line = CustomerOrderLine(
        itemId: liveItem.id,
        itemName: liveItem.name,
        imageUrl: liveItem.imageUrl,
        quantity: ci.quantity,
        unitPrice: liveItem.sellingPriceUGX,
      );
      resolvedLines.add(line);
      authoritativeSubtotal += line.lineTotal;
    }

    // Atomically deduct stock after full validation succeeds
    for (final line in resolvedLines) {
      final liveItem = itemById[line.itemId]!;
      liveItem.tryReduceStock(line.quantity);
    }

    _orderSeq++;
    final now = DateTime.now();
    final safeDeliveryFee = deliveryFee < 0 ? 0.0 : deliveryFee;
    final order = CustomerMarketplaceOrder(
      orderId: 'MKT-$_orderSeq',
      customerId: customer.customerId,
      customerName: customer.fullName,
      customerPhone: customer.phone,
      deliveryAddress: cleanAddress,
      businessId: business.id,
      branchId: cartItems.first.branchId,
      currencyCode: business.currencyCode,
      lines: resolvedLines,
      subtotal: authoritativeSubtotal,
      deliveryFee: safeDeliveryFee,
      totalAmount: authoritativeSubtotal + safeDeliveryFee,
      paymentMethod: paymentMethod,
      paymentVerified: paymentVerified,
      status: paymentVerified
          ? CustomerOrderStatus.confirmed
          : CustomerOrderStatus.pending,
      createdAt: now,
      updatedAt: now,
    );

    _orders.insert(0, order);
    if (cleanIdem.isNotEmpty) {
      _ordersByIdempotencyKey[cleanIdem] = order;
    }
    _cartsByCustomerId.remove(customerId);

    return CustomerMarketplaceCheckoutResult(success: true, order: order);
  }

  String? cancelOrRefundCustomerOrder({
    required String orderId,
    required String requestingCustomerId,
    required List<CatalogItemModel> catalogItems,
    required String reason,
  }) {
    final idx = _orders.indexWhere((o) => o.orderId == orderId);
    if (idx == -1) return 'Order not found.';
    final order = _orders[idx];
    if (order.customerId != requestingCustomerId) {
      return 'Unauthorized: order belongs to another customer.';
    }
    if (order.status == CustomerOrderStatus.delivered ||
        order.status == CustomerOrderStatus.cancelled ||
        order.status == CustomerOrderStatus.refunded) {
      return 'Order in status ${order.status.name} cannot be cancelled/refunded.';
    }

    // Restore stock for each line item
    final itemById = {
      for (final i in catalogItems)
        if (i.businessId == order.businessId) i.id: i,
    };
    for (final line in order.lines) {
      itemById[line.itemId]?.increaseStock(line.quantity);
    }

    _orders[idx] = order.copyWith(
      status: order.paymentVerified
          ? CustomerOrderStatus.refunded
          : CustomerOrderStatus.cancelled,
      refundReason: reason.trim().isEmpty
          ? 'Customer requested cancellation'
          : reason.trim(),
      updatedAt: DateTime.now(),
    );
    return null;
  }
}
