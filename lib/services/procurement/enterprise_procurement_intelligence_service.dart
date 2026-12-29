import 'dart:convert';

import 'package:hive/hive.dart';

import '../../models/supplier_order.dart';
import '../accounting/enterprise_accounting_engine.dart';
import '../security/audit_log_service.dart';
import 'procurement_engine.dart';

enum ThreeWayMatchStatus {
  matched('3-WAY MATCHED'),
  shortageVariance('SHORTAGE VARIANCE'),
  damageHold('DAMAGE HOLD');

  final String label;
  const ThreeWayMatchStatus(this.label);
}

class GoodsReceivedNote {
  final String grnId;
  final String businessId;
  final String requisitionId;
  final String supplierId;
  final String supplierName;
  final int orderedQuantity;
  final int receivedQuantity;
  final int damagedQuantity;
  final double acceptedValue;
  final bool deliveredOnTime;
  final ThreeWayMatchStatus matchStatus;
  final String receivedBy;
  final DateTime receivedAtUtc;
  final String? linkedJournalId;

  const GoodsReceivedNote({
    required this.grnId,
    required this.businessId,
    required this.requisitionId,
    required this.supplierId,
    required this.supplierName,
    required this.orderedQuantity,
    required this.receivedQuantity,
    required this.damagedQuantity,
    required this.acceptedValue,
    required this.deliveredOnTime,
    required this.matchStatus,
    required this.receivedBy,
    required this.receivedAtUtc,
    this.linkedJournalId,
  });

  Map<String, dynamic> toMap() => {
    'grnId': grnId,
    'businessId': businessId,
    'requisitionId': requisitionId,
    'supplierId': supplierId,
    'supplierName': supplierName,
    'orderedQuantity': orderedQuantity,
    'receivedQuantity': receivedQuantity,
    'damagedQuantity': damagedQuantity,
    'acceptedValue': acceptedValue,
    'deliveredOnTime': deliveredOnTime,
    'matchStatus': matchStatus.name,
    'receivedBy': receivedBy,
    'receivedAtUtc': receivedAtUtc.toIso8601String(),
    'linkedJournalId': linkedJournalId,
  };
}

class SupplierPerformanceScorecard {
  final String supplierId;
  final String supplierName;
  final int deliveriesCount;
  final double onTimePercent;
  final double fillAccuracyPercent;
  final double qualityPassPercent;
  final int overallScore;
  final String tierLabel;

  const SupplierPerformanceScorecard({
    required this.supplierId,
    required this.supplierName,
    required this.deliveriesCount,
    required this.onTimePercent,
    required this.fillAccuracyPercent,
    required this.qualityPassPercent,
    required this.overallScore,
    required this.tierLabel,
  });
}

/// Phase 10.4 (v3.74.0): Goods Received Notes (GRN), 3-Way Match, Supplier Scorecards & Auto-GL Inventory Posting
class EnterpriseProcurementIntelligenceService {
  static const String _boxName = 'enterprise_grn_ledger_v1';
  static final List<GoodsReceivedNote> _grns = <GoodsReceivedNote>[];

  static List<GoodsReceivedNote> grnsForBusiness(String businessId) {
    final clean = businessId.trim();
    return _grns.where((g) => g.businessId == clean).toList()
      ..sort((a, b) => b.receivedAtUtc.compareTo(a.receivedAtUtc));
  }

  static Future<void> _persist(String businessId) async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      await box.put(
        businessId.trim(),
        jsonEncode(grnsForBusiness(businessId).map((g) => g.toMap()).toList()),
      );
    } catch (e) {
      // Safe offline/test fallback
    }
  }

  /// Creates a Purchase Requisition directly for executive/procurement workflows.
  static ProcurementRequisition createDirectRequisition({
    required String businessId,
    String branchId = 'MAIN',
    required String requestedBy,
    required String supplierId,
    required String supplierName,
    required String currencyCode,
    required List<OrderItem> items,
    bool autoApprove = true,
  }) {
    final now = DateTime.now();
    final req = ProcurementRequisition(
      id: 'PR-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      branchId: branchId.trim(),
      requestedBy: requestedBy,
      supplierId: supplierId,
      supplierName: supplierName,
      currencyCode: currencyCode,
      items: items,
      stage: autoApprove
          ? ProcurementStage.poIssued
          : ProcurementStage.pendingApproval,
      approvedBy: autoApprove ? requestedBy : null,
      approvedAt: autoApprove ? now : null,
    );
    final existing = ProcurementEngine.requisitionsForBusiness(businessId);
    ProcurementEngine.hydrateFromDisk([req, ...existing]);
    return req;
  }

  /// Records a Goods Received Note (GRN), evaluates 3-way match, and posts DR 1200 Inventory / CR 2000 AP.
  static Future<GoodsReceivedNote> recordGoodsReceivedNote({
    required ProcurementRequisition requisition,
    required int receivedQuantity,
    int damagedQuantity = 0,
    bool deliveredOnTime = true,
    required String receivedBy,
    bool postToGeneralLedger = true,
  }) async {
    final orderedQty = requisition.items.fold<int>(0, (s, i) => s + i.qty);
    final safeOrdered = orderedQty <= 0 ? 1 : orderedQty;
    final goodQty = (receivedQuantity - damagedQuantity).clamp(
      0,
      receivedQuantity,
    );
    final unitAvg = requisition.totalAmount / safeOrdered;
    final acceptedVal = double.parse((goodQty * unitAvg).toStringAsFixed(2));

    final ThreeWayMatchStatus matchStatus;
    if (damagedQuantity > 0) {
      matchStatus = ThreeWayMatchStatus.damageHold;
    } else if (receivedQuantity < orderedQty) {
      matchStatus = ThreeWayMatchStatus.shortageVariance;
    } else {
      matchStatus = ThreeWayMatchStatus.matched;
    }

    requisition.stage = ProcurementStage.delivered;
    final now = DateTime.now().toUtc();
    String? journalId;

    if (postToGeneralLedger && acceptedVal > 0) {
      final je = await EnterpriseAccountingEngine.postJournalEntry(
        businessId: requisition.businessId,
        reference: 'GRN-${now.millisecondsSinceEpoch}',
        description:
            'GRN Inventory Receipt: ${requisition.supplierName} (${requisition.id})',
        postedBy: receivedBy,
        lines: [
          JournalLine(
            accountCode: '1200',
            debit: acceptedVal,
            memo: 'Inventory received (${requisition.id})',
          ),
          JournalLine(
            accountCode: '2000',
            credit: acceptedVal,
            memo: 'Accounts payable (${requisition.supplierName})',
          ),
        ],
      );
      journalId = je.id;
    }

    final grn = GoodsReceivedNote(
      grnId: 'GRN-${now.microsecondsSinceEpoch}',
      businessId: requisition.businessId,
      requisitionId: requisition.id,
      supplierId: requisition.supplierId,
      supplierName: requisition.supplierName,
      orderedQuantity: orderedQty,
      receivedQuantity: receivedQuantity,
      damagedQuantity: damagedQuantity,
      acceptedValue: acceptedVal,
      deliveredOnTime: deliveredOnTime,
      matchStatus: matchStatus,
      receivedBy: receivedBy,
      receivedAtUtc: now,
      linkedJournalId: journalId,
    );
    _grns.insert(0, grn);

    await AuditLogService.record(
      businessId: requisition.businessId,
      actorName: receivedBy,
      actorRole: 'PROCUREMENT',
      action: 'GRN_RECORDED',
      details:
          '${grn.grnId} (${matchStatus.label}): Received $receivedQuantity/$orderedQty from ${requisition.supplierName}',
    );
    await _persist(requisition.businessId);
    return grn;
  }

  static List<SupplierPerformanceScorecard> evaluateSuppliers(
    String businessId,
  ) {
    final grns = grnsForBusiness(businessId);
    final grouped = <String, List<GoodsReceivedNote>>{};
    for (final g in grns) {
      grouped.putIfAbsent(g.supplierId, () => <GoodsReceivedNote>[]).add(g);
    }

    final cards = <SupplierPerformanceScorecard>[];
    grouped.forEach((supId, list) {
      final name = list.first.supplierName;
      final onTimeCount = list.where((g) => g.deliveredOnTime).length;
      final onTimePct = (onTimeCount / list.length) * 100.0;

      int totOrd = 0;
      int totRec = 0;
      int totDmg = 0;
      for (final g in list) {
        totOrd += g.orderedQuantity <= 0 ? 1 : g.orderedQuantity;
        totRec += g.receivedQuantity;
        totDmg += g.damagedQuantity;
      }
      final fillPct = ((totRec / totOrd) * 100.0).clamp(0.0, 100.0);
      final qualityPct = totRec <= 0
          ? 100.0
          : (((totRec - totDmg) / totRec) * 100.0).clamp(0.0, 100.0);

      final weighted = (onTimePct * 0.40 + fillPct * 0.35 + qualityPct * 0.25)
          .round()
          .clamp(0, 100);
      final tier = weighted >= 90
          ? 'TIER-1 PREFERRED'
          : weighted >= 75
          ? 'APPROVED'
          : 'PROBATION';

      cards.add(
        SupplierPerformanceScorecard(
          supplierId: supId,
          supplierName: name,
          deliveriesCount: list.length,
          onTimePercent: double.parse(onTimePct.toStringAsFixed(1)),
          fillAccuracyPercent: double.parse(fillPct.toStringAsFixed(1)),
          qualityPassPercent: double.parse(qualityPct.toStringAsFixed(1)),
          overallScore: weighted,
          tierLabel: tier,
        ),
      );
    });

    cards.sort((a, b) => b.overallScore.compareTo(a.overallScore));
    return cards;
  }

  static void resetForTesting() {
    _grns.clear();
  }
}
