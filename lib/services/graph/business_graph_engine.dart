import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/business_ontology.dart';
import '../../core/ontology/money.dart';
import '../../models/business_model.dart';
import '../../models/catalog_item_model.dart';
import '../../models/daily_record_model.dart';
import '../../models/pos_receipt_model.dart';
import '../intelligence/unified_dataset.dart';

class GraphEdge {
  final String fromNodeId;
  final String relationType; // 'AT_BRANCH', 'CONTAINS_PRODUCT', 'SOLD_BY', 'PURCHASED_BY', 'SUPPLIED_BY'
  final String toNodeId;
  final double weightValue;

  const GraphEdge({
    required this.fromNodeId,
    required this.relationType,
    required this.toNodeId,
    this.weightValue = 1.0,
  });
}

class GraphEntitySummary {
  final String nodeId;
  final OntologyEntity entityType;
  final String label;
  final Money revenue;
  final Money cogs;
  final Money expense;
  final double units;
  final int transactionCount;

  const GraphEntitySummary({
    required this.nodeId,
    required this.entityType,
    required this.label,
    required this.revenue,
    required this.cogs,
    required this.expense,
    required this.units,
    required this.transactionCount,
  });

  Money get grossProfit => revenue - cogs;
  Money get netProfit => revenue - cogs - expense;
  double get netMarginPercent =>
      revenue.amount > 0 ? (netProfit.amount / revenue.amount) * 100.0 : 0.0;
}

class BusinessKnowledgeGraph {
  final String businessId;
  final String currencyCode;
  final DateTime builtAtUtc;
  final List<UnifiedRecord> unifiedTransactions;
  final List<GraphEdge> edges;
  final Map<String, GraphEntitySummary> branchNodes;
  final Map<String, GraphEntitySummary> productNodes;
  final Map<String, GraphEntitySummary> categoryNodes;
  final Map<String, GraphEntitySummary> staffNodes;
  final Map<String, GraphEntitySummary> customerNodes;
  final int externalDatasetsLinked;

  const BusinessKnowledgeGraph({
    required this.businessId,
    required this.currencyCode,
    required this.builtAtUtc,
    required this.unifiedTransactions,
    required this.edges,
    required this.branchNodes,
    required this.productNodes,
    required this.categoryNodes,
    required this.staffNodes,
    required this.customerNodes,
    required this.externalDatasetsLinked,
  });

  Money get totalRevenue => unifiedTransactions.fold(
    Money.zero(currencyCode),
    (sum, r) => sum + (r.revenue ?? Money.zero(currencyCode)),
  );

  Money get totalCogs => unifiedTransactions.fold(
    Money.zero(currencyCode),
    (sum, r) => sum + (r.cogs ?? Money.zero(currencyCode)),
  );

  Money get totalExpenses => unifiedTransactions.fold(
    Money.zero(currencyCode),
    (sum, r) => sum + (r.expense ?? Money.zero(currencyCode)),
  );

  Money get netProfit => totalRevenue - totalCogs - totalExpenses;
}

class BusinessGraphStore {
  static final Map<String, List<UnifiedDataset>> _datasetsByBusiness =
      <String, List<UnifiedDataset>>{};

  static List<UnifiedDataset> datasetsFor(String businessId) =>
      List.unmodifiable(
        _datasetsByBusiness[businessId.trim()] ?? const <UnifiedDataset>[],
      );

  static void attachDataset(UnifiedDataset dataset) {
    final list = _datasetsByBusiness.putIfAbsent(
      dataset.businessId.trim(),
      () => <UnifiedDataset>[],
    );
    list.removeWhere((d) => d.sourceName == dataset.sourceName);
    list.add(dataset);
  }

  static void removeDataset(String businessId, String datasetId) {
    _datasetsByBusiness[businessId.trim()]?.removeWhere(
      (d) => d.datasetId == datasetId,
    );
  }
}

class BusinessGraphEngine {
  static BusinessKnowledgeGraph buildGraph({
    required TenantDataContext tenant,
    required BusinessModel business,
    required List<DailyRecordModel> internalRecords,
    required List<CatalogItemModel> internalItems,
    required List<PosReceiptModel> internalReceipts,
    List<UnifiedDataset> externalDatasets = const [],
  }) {
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.businessGraph);
    for (final ds in externalDatasets) {
      if (ds.businessId != tenant.businessId) {
        throw StateError(
          'Cross-tenant dataset blocked: dataset ${ds.datasetId} belongs to ${ds.businessId}, expected ${tenant.businessId}.',
        );
      }
    }

    final curr = tenant.currencyCode;
    final branchNameById = {for (final b in business.branches) b.id: b.name};
    final itemById = {for (final i in internalItems) i.id: i};
    final itemByNameLower = {
      for (final i in internalItems) i.name.trim().toLowerCase(): i,
    };

    final allUnified = <UnifiedRecord>[];
    final edges = <GraphEdge>[];

    // 1. Project internal POS receipts into canonical UnifiedRecords
    for (final rec in internalReceipts) {
      final branchLabel = branchNameById[rec.branchId] ?? 'Main Branch';
      for (final line in rec.items) {
        final catItem = itemById[line.itemId];
        final unitCost = catItem?.costPriceUGX ?? 0.0;
        final rev = Money(amount: line.lineTotalUGX, currencyCode: curr);
        final cogs = Money(
          amount: unitCost * line.quantity,
          currencyCode: curr,
        );
        final uRec = UnifiedRecord(
          sourceRowNumber: 0,
          sheetName: 'TMG_POS',
          canonicalValues: {
            CanonicalField.transactionDate: rec.createdAt,
            CanonicalField.branch: branchLabel,
            CanonicalField.product: line.name,
            CanonicalField.category: line.category.trim().isEmpty
                ? 'General'
                : line.category.trim(),
            CanonicalField.employee: rec.cashierName.trim().isEmpty
                ? 'Staff'
                : rec.cashierName.trim(),
            CanonicalField.customer: rec.customerName.trim().isEmpty
                ? 'Walk-in'
                : rec.customerName.trim(),
            CanonicalField.paymentMethod: rec.paymentMethod.displayName,
            CanonicalField.quantity: line.quantity.toDouble(),
            CanonicalField.revenue: rev,
            CanonicalField.cogs: cogs,
            CanonicalField.invoice: rec.receiptNumber,
          },
        );
        allUnified.add(uRec);
      }
    }

    // 2. Project daily shift expenses & non-receipt daily sales
    for (final dr in internalRecords) {
      final branchLabel = branchNameById[dr.branchId] ?? 'Main Branch';
      if (dr.totalExpensesUGX > 0) {
        allUnified.add(
          UnifiedRecord(
            sourceRowNumber: 0,
            sheetName: 'TMG_SHIFT_LEDGER',
            canonicalValues: {
              CanonicalField.transactionDate: dr.date,
              CanonicalField.branch: branchLabel,
              CanonicalField.employee: dr.recordedByWorkerName,
              CanonicalField.category: 'Shift Operating Expense',
              CanonicalField.expense: Money(
                amount: dr.totalExpensesUGX,
                currencyCode: curr,
              ),
            },
          ),
        );
      }
      if (internalReceipts.isEmpty && !dr.isClosedDay && dr.totalSalesUGX > 0) {
        allUnified.add(
          UnifiedRecord(
            sourceRowNumber: 0,
            sheetName: 'TMG_SHIFT_LEDGER',
            canonicalValues: {
              CanonicalField.transactionDate: dr.date,
              CanonicalField.branch: branchLabel,
              CanonicalField.employee: dr.recordedByWorkerName,
              CanonicalField.category: 'General Sales',
              CanonicalField.revenue: Money(
                amount: dr.totalSalesUGX,
                currencyCode: curr,
              ),
            },
          ),
        );
      }
    }

    // 3. Merge external UnifiedDatasets & auto-enrich missing COGS/Category from catalog graph
    final attached = [
      ...BusinessGraphStore.datasetsFor(tenant.businessId),
      ...externalDatasets,
    ];
    for (final ds in attached) {
      for (final row in ds.records) {
        final enriched = Map<CanonicalField, dynamic>.from(row.canonicalValues);
        final prodName = enriched[CanonicalField.product]?.toString().trim();
        if (prodName != null && prodName.isNotEmpty) {
          final matchedItem = itemByNameLower[prodName.toLowerCase()];
          if (matchedItem != null) {
            enriched.putIfAbsent(
              CanonicalField.category,
              () => matchedItem.category,
            );
            if (!enriched.containsKey(CanonicalField.cogs) &&
                matchedItem.costPriceUGX > 0) {
              final qty =
                  (enriched[CanonicalField.quantity] as num?)?.toDouble() ??
                  1.0;
              enriched[CanonicalField.cogs] = Money(
                amount: matchedItem.costPriceUGX * qty,
                currencyCode: curr,
              );
            }
          }
        }
        enriched.putIfAbsent(
          CanonicalField.branch,
          () => business.branches.isNotEmpty
              ? business.branches.first.name
              : 'Main Branch',
        );
        enriched.putIfAbsent(
          CanonicalField.category,
          () => 'Imported (${ds.sourceName})',
        );
        allUnified.add(
          UnifiedRecord(
            sourceRowNumber: row.sourceRowNumber,
            sheetName: row.sheetName,
            canonicalValues: enriched,
            unmappedAttributes: row.unmappedAttributes,
          ),
        );
      }
    }

    // 4. Aggregate Entity Nodes & Build Relational Edges
    final branchAcc = <String, _NodeAccumulator>{};
    final prodAcc = <String, _NodeAccumulator>{};
    final catAcc = <String, _NodeAccumulator>{};
    final staffAcc = <String, _NodeAccumulator>{};
    final custAcc = <String, _NodeAccumulator>{};

    for (final u in allUnified) {
      final b = (u.branch ?? 'Main Branch').trim();
      final p = (u.product ?? '').trim();
      final c = (u.category ?? 'General').trim();
      final s = (u.employee ?? '').trim();
      final cust = (u.customer ?? '').trim();
      final rev = u.revenue?.amount ?? 0.0;
      final cogs = u.cogs?.amount ?? 0.0;
      final exp = u.expense?.amount ?? 0.0;
      final qty = u.quantity ?? (rev > 0 ? 1.0 : 0.0);

      branchAcc
          .putIfAbsent(b, () => _NodeAccumulator(OntologyEntity.branch, b))
          .add(rev, cogs, exp, qty);
      catAcc
          .putIfAbsent(c, () => _NodeAccumulator(OntologyEntity.product, c))
          .add(rev, cogs, exp, qty);

      if (p.isNotEmpty) {
        prodAcc
            .putIfAbsent(p, () => _NodeAccumulator(OntologyEntity.product, p))
            .add(rev, cogs, exp, qty);
        edges.add(
          GraphEdge(
            fromNodeId: 'branch:$b',
            relationType: 'SOLD_PRODUCT',
            toNodeId: 'product:$p',
            weightValue: rev,
          ),
        );
      }
      if (s.isNotEmpty) {
        staffAcc
            .putIfAbsent(s, () => _NodeAccumulator(OntologyEntity.employee, s))
            .add(rev, cogs, exp, qty);
        edges.add(
          GraphEdge(
            fromNodeId: 'staff:$s',
            relationType: 'OPERATED_AT',
            toNodeId: 'branch:$b',
            weightValue: rev,
          ),
        );
      }
      if (cust.isNotEmpty && cust != 'Walk-in') {
        custAcc
            .putIfAbsent(
              cust,
              () => _NodeAccumulator(OntologyEntity.customer, cust),
            )
            .add(rev, cogs, exp, qty);
        if (p.isNotEmpty) {
          edges.add(
            GraphEdge(
              fromNodeId: 'customer:$cust',
              relationType: 'PURCHASED',
              toNodeId: 'product:$p',
              weightValue: rev,
            ),
          );
        }
      }
    }

    return BusinessKnowledgeGraph(
      businessId: tenant.businessId,
      currencyCode: curr,
      builtAtUtc: DateTime.now().toUtc(),
      unifiedTransactions: allUnified,
      edges: edges,
      branchNodes: {
        for (final e in branchAcc.entries) e.key: e.value.build(curr),
      },
      productNodes: {
        for (final e in prodAcc.entries) e.key: e.value.build(curr),
      },
      categoryNodes: {
        for (final e in catAcc.entries) e.key: e.value.build(curr),
      },
      staffNodes: {
        for (final e in staffAcc.entries) e.key: e.value.build(curr),
      },
      customerNodes: {
        for (final e in custAcc.entries) e.key: e.value.build(curr),
      },
      externalDatasetsLinked: attached.length,
    );
  }
}

class _NodeAccumulator {
  final OntologyEntity type;
  final String label;
  double rev = 0.0;
  double cogs = 0.0;
  double exp = 0.0;
  double units = 0.0;
  int txns = 0;

  _NodeAccumulator(this.type, this.label);

  void add(double r, double c, double e, double q) {
    rev += r;
    cogs += c;
    exp += e;
    units += q;
    txns += 1;
  }

  GraphEntitySummary build(String currencyCode) => GraphEntitySummary(
    nodeId: '${type.canonicalName.toLowerCase()}:$label',
    entityType: type,
    label: label,
    revenue: Money(amount: rev, currencyCode: currencyCode),
    cogs: Money(amount: cogs, currencyCode: currencyCode),
    expense: Money(amount: exp, currencyCode: currencyCode),
    units: units,
    transactionCount: txns,
  );
}
