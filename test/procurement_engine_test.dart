import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/supplier_model.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/procurement/procurement_engine.dart';

void main() {
  group('Priority 1: Enterprise Procurement Engine (PR -> Approval -> PO -> Delivery -> Restock -> Payment)', () {
    setUp(() {
      ProcurementEngine.clearForTest();
    });
    test('1. Maps to BosModule.marketplace and enforces approval threshold on high-value requests', () {
      expect(
        BosGovernanceGuard.pillarForRoute('procurement_engine'),
        equals(BosModule.marketplace),
      );
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      store.allSuppliers.add(
        SupplierModel(
          id: 'sup_kampala_01',
          businessId: biz.id,
          name: 'Tororo Cement Distributors',
          phone: '+256772300400',
        ),
      );
      final pr = ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: branchId,
        supplierId: 'sup_kampala_01',
        items: const [
          OrderItem(
            name: 'Tororo Cement 50kg',
            qty: 50,
            unit: 'bags',
            expectedPrice: 31000,
          ),
        ],
        approvalThreshold: 500000,
      );
      expect(pr.totalAmount, equals(1550000));
      expect(pr.stage, equals(ProcurementStage.pendingApproval));
      expect(
        ProcurementEngine.issuePurchaseOrder(
          store: store,
          requisitionId: pr.id,
        ),
        isNull,
      );
      final approveErr = ProcurementEngine.approveRequisition(
        store: store,
        requisitionId: pr.id,
      );
      expect(approveErr, isNull);
      expect(pr.stage, equals(ProcurementStage.approved));
    });
    test('2. Full End-to-End Lifecycle: Issue PO -> Receive Delivery -> Auto-Restock -> Settle Invoice', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      final branchId = biz.branches.first.id;
      store.allSuppliers.add(
        SupplierModel(
          id: 'sup_agro_01',
          businessId: biz.id,
          name: 'Nile Agro Wholesale',
          phone: '+256701999888',
        ),
      );
      store.addCatalogItem(
        CatalogItemModel(
          id: 'item_sugar_01',
          businessId: biz.id,
          branchId: branchId,
          name: 'Kakira Sugar 50kg',
          category: 'Groceries',
          costPriceUGX: 165000,
          sellingPriceUGX: 185000,
          stockQty: 3,
          reorderLevel: 10,
          trackStock: true,
        ),
      );
      final pr = ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: branchId,
        supplierId: 'sup_agro_01',
        items: const [
          OrderItem(
            name: 'Kakira Sugar 50kg',
            qty: 20,
            unit: 'bags',
            expectedPrice: 165000,
          ),
        ],
      );
      ProcurementEngine.approveRequisition(store: store, requisitionId: pr.id);
      final po = ProcurementEngine.issuePurchaseOrder(
        store: store,
        requisitionId: pr.id,
      );
      expect(po, isNotNull);
      expect(po!.id, startsWith('PO-'));
      expect(pr.stage, equals(ProcurementStage.poIssued));
      expect(store.supplierOrders.any((o) => o.id == po.id), isTrue);
      final recErr = ProcurementEngine.receiveDeliveryAndRestock(
        store: store,
        requisitionId: pr.id,
        supplierInvoiceRef: 'INV-8841',
      );
      expect(recErr, isNull);
      expect(pr.stage, equals(ProcurementStage.delivered));
      final updatedItem = store.allCatalogItems.firstWhere(
        (c) => c.id == 'item_sugar_01',
      );
      expect(updatedItem.stockQty, equals(23));
      expect(
        store.supplierOrders.firstWhere((o) => o.id == po.id).status,
        equals(SupplierOrderStatus.delivered),
      );
      final payErr = ProcurementEngine.settleSupplierInvoice(
        store: store,
        requisitionId: pr.id,
        paymentAmount: 3300000,
      );
      expect(payErr, isNull);
      expect(pr.stage, equals(ProcurementStage.invoicedAndPaid));
      expect(pr.balanceDue, equals(0));
      expect(
        store.allSuppliers
            .firstWhere((s) => s.id == 'sup_agro_01')
            .balanceOwedUGX,
        equals(0),
      );
    });

    test('3. SUP-001: no settle before delivery, no overpay, retry-safe', () {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final biz = store.activeBusiness;
      store.allSuppliers.add(
        SupplierModel(id: 'sup_1', businessId: biz.id, name: 'S'),
      );
      final pr = ProcurementEngine.createPurchaseRequest(
        store: store,
        branchId: biz.branches.first.id,
        supplierId: 'sup_1',
        items: const [
          OrderItem(name: 'X', qty: 2, unit: 'pcs', expectedPrice: 1000),
        ],
      );
      ProcurementEngine.approveRequisition(store: store, requisitionId: pr.id);
      ProcurementEngine.issuePurchaseOrder(store: store, requisitionId: pr.id);
      expect(
        ProcurementEngine.settleSupplierInvoice(
          store: store,
          requisitionId: pr.id,
          paymentAmount: 2000,
        ),
        isNotNull,
      );
      expect(pr.amountPaid, 0);
      expect(
        ProcurementEngine.receiveDeliveryAndRestock(
          store: store,
          requisitionId: pr.id,
          supplierInvoiceRef: 'INV-1',
        ),
        isNull,
      );
      expect(
        ProcurementEngine.settleSupplierInvoice(
          store: store,
          requisitionId: pr.id,
          paymentAmount: 2001,
        ),
        isNotNull,
      );
      expect(
        ProcurementEngine.settleSupplierInvoice(
          store: store,
          requisitionId: pr.id,
          paymentAmount: 1200,
        ),
        isNull,
      );
      expect(
        ProcurementEngine.settleSupplierInvoice(
          store: store,
          requisitionId: pr.id,
          paymentAmount: 801,
        ),
        isNotNull,
      );
      expect(
        ProcurementEngine.settleSupplierInvoice(
          store: store,
          requisitionId: pr.id,
          paymentAmount: 800,
        ),
        isNull,
      );
      expect(
        ProcurementEngine.settleSupplierInvoice(
          store: store,
          requisitionId: pr.id,
          paymentAmount: 800,
        ),
        isNotNull,
      );
      expect(pr.amountPaid, 2000);
      expect(
        store.allSuppliers.firstWhere((s) => s.id == 'sup_1').balanceOwedUGX,
        0,
      );
    });
  });
}
