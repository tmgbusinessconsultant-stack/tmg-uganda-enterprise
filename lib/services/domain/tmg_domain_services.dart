import '../../models/catalog_item_model.dart';
import '../../models/pos_receipt_model.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';
import '../security/pin_policy_service.dart';

class PosDomainService {
  final TmgStore store;
  const PosDomainService(this.store);

  String formatPrice(num amount) => store.money(amount);

  PosReceiptModel? checkout({
    required String branchId,
    required String workerName,
    PaymentMethod paymentMethod = PaymentMethod.cash,
    String customerName = 'Walk-In Customer',
    String customerPhone = '',
    double discountUGX = 0,
    String? discountLabel,
    double expensesUGX = 0,
  }) {
    final receipt = store.checkoutCartWithReceipt(
      branchId: branchId,
      workerName: workerName,
      paymentMethod: paymentMethod,
      customerName: customerName,
      customerPhone: customerPhone,
      discountUGX: discountUGX,
      discountLabel: discountLabel,
      expensesUGX: expensesUGX,
    );
    if (receipt != null) {
      AuditLogService.record(
        actorRole: store.currentUserRole ?? 'WORKER',
        actorName: workerName,
        businessId: store.activeBusiness.id,
        action: AuditEvents.saleCreated,
        details:
            'Receipt ${receipt.receiptNumber} (${store.formatMoney(receipt.finalTotalUGX)}) via ${paymentMethod.displayName}.',
      );
    }
    return receipt;
  }
}

class InventoryDomainService {
  final TmgStore store;
  const InventoryDomainService(this.store);

  List<CatalogItemModel> itemsForBranch(String branchId) =>
      store.itemsForBranch(branchId);

  String? createItem(CatalogItemModel item) {
    final err = store.addCatalogItem(item);
    if (err == null) {
      AuditLogService.record(
        actorRole: store.currentUserRole ?? 'BOSS',
        actorName: store.loggedInUserName.isEmpty
            ? store.activeBusiness.bossName
            : store.loggedInUserName,
        businessId: store.activeBusiness.id,
        action: AuditEvents.itemCreated,
        details:
            'Created item "${item.name}" at ${store.formatMoney(item.sellingPriceUGX)}.',
      );
    }
    return err;
  }
}

class SecurityDomainService {
  static String hashPin(String rawPin) => PinPolicyService.hashPin(rawPin);
  static bool verifyPin(String enteredPin, String storedPinOrHash) =>
      PinPolicyService.verifyPin(enteredPin, storedPinOrHash);
}
