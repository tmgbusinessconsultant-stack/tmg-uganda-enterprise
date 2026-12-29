import '../offline/tmg_store.dart';

enum GlobalSearchEntityType {
  customer('CUSTOMER', 'Customer'),
  supplier('SUPPLIER', 'Supplier'),
  employee('EMPLOYEE', 'Staff / Team'),
  branch('BRANCH', 'Branch'),
  product('PRODUCT', 'Product / Stock'),
  receipt('RECEIPT', 'POS Receipt'),
  ledgerEvent('LEDGER', 'Journal Event');

  final String code;
  final String label;
  const GlobalSearchEntityType(this.code, this.label);
}

class GlobalSearchHit {
  final String id;
  final GlobalSearchEntityType type;
  final String title;
  final String subtitle;
  final String amountOrMeta;

  const GlobalSearchHit({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.amountOrMeta,
  });
}

class GlobalEnterpriseSearchService {
  /// Searches across the Unified Business Entity Graph (Customers, Suppliers, Staff, Branches, Products, Receipts, Journal Events)
  static List<GlobalSearchHit> search({
    required TmgStore store,
    required String query,
    String categoryFilter = 'ALL', // ALL | ENTITIES | PRODUCTS | FINANCE
  }) {
    final q = query.trim().toLowerCase();
    final biz = store.activeBusiness;
    final hits = <GlobalSearchHit>[];

    bool matches(String a, [String b = '', String c = '']) {
      if (q.isEmpty) return true;
      return a.toLowerCase().contains(q) ||
          b.toLowerCase().contains(q) ||
          c.toLowerCase().contains(q);
    }

    if (categoryFilter == 'ALL' || categoryFilter == 'ENTITIES') {
      // Branches
      for (final br in biz.branches) {
        if (matches(br.name, br.id)) {
          hits.add(
            GlobalSearchHit(
              id: br.id,
              type: GlobalSearchEntityType.branch,
              title: br.name,
              subtitle:
                  'Hours: ${br.openTime} - ${br.closeTime} \u2022 ${br.workers.length} staff',
              amountOrMeta: 'BRANCH',
            ),
          );
        }
        // Staff / Employees
        for (final w in br.workers) {
          if (matches(w.name, br.name, w.role)) {
            hits.add(
              GlobalSearchHit(
                id: w.id,
                type: GlobalSearchEntityType.employee,
                title: w.name,
                subtitle: '${w.role} \u2022 ${br.name}',
                amountOrMeta: 'ACTIVE',
              ),
            );
          }
        }
      }

      // Customers
      for (final c in store.customers.where((c) => c.businessId == biz.id)) {
        if (matches(c.name, c.phone, c.id)) {
          hits.add(
            GlobalSearchHit(
              id: c.id,
              type: GlobalSearchEntityType.customer,
              title: c.name,
              subtitle:
                  'Phone: ${c.phone.isEmpty ? "N/A" : c.phone} \u2022 Spent: ${store.formatMoney(c.totalSpentUGX)}',
              amountOrMeta: c.creditBalanceUGX > 0
                  ? 'Credit: ${store.formatMoney(c.creditBalanceUGX)}'
                  : 'VIP / CRM',
            ),
          );
        }
      }

      // Suppliers
      for (final s in store.allSuppliers.where((s) => s.businessId == biz.id)) {
        if (matches(s.name, s.phone, s.category)) {
          hits.add(
            GlobalSearchHit(
              id: s.id,
              type: GlobalSearchEntityType.supplier,
              title: s.name,
              subtitle: '${s.category} \u2022 ${s.phone}',
              amountOrMeta: 'SUPPLIER',
            ),
          );
        }
      }
    }

    if (categoryFilter == 'ALL' || categoryFilter == 'PRODUCTS') {
      for (final item in store.itemsForBranch('ALL')) {
        if (matches(item.name, item.category, item.barcode ?? '')) {
          hits.add(
            GlobalSearchHit(
              id: item.id,
              type: GlobalSearchEntityType.product,
              title: item.name,
              subtitle: '${item.category} \u2022 Stock: ${item.stockQty} units',
              amountOrMeta: store.formatMoney(item.sellingPriceUGX),
            ),
          );
        }
      }
    }

    if (categoryFilter == 'ALL' || categoryFilter == 'FINANCE') {
      for (final r in store.receiptsForBranch('ALL').take(80)) {
        if (matches(r.receiptNumber, r.customerName, r.cashierName)) {
          hits.add(
            GlobalSearchHit(
              id: r.id,
              type: GlobalSearchEntityType.receipt,
              title: r.receiptNumber,
              subtitle:
                  '${r.customerName} \u2022 ${r.branchName} (${r.paymentMethod.name})',
              amountOrMeta: store.formatMoney(r.finalTotalUGX),
            ),
          );
        }
      }

      for (final ev
          in store.allDomainEvents
              .where((e) => e.businessId == biz.id)
              .take(50)) {
        final ref = ev.payload['receiptNumber']?.toString() ?? ev.eventId;
        if (matches(ev.eventType, ref, ev.actorRole)) {
          hits.add(
            GlobalSearchHit(
              id: ev.eventId,
              type: GlobalSearchEntityType.ledgerEvent,
              title: '${ev.eventType} \u2022 $ref',
              subtitle:
                  'Actor: ${ev.actorRole} \u2022 ${ev.syncedToCloud ? "Cloud Synced" : "Pending Outbox"}',
              amountOrMeta: store.formatMoney(ev.totalAmountMinor / 100.0),
            ),
          );
        }
      }
    }

    return hits.take(40).toList();
  }
}
