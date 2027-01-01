import 'dart:convert';

import 'package:hive/hive.dart';

import '../accounting/enterprise_accounting_engine.dart';
import '../governance/enterprise_task_approval_engine.dart';
import '../security/audit_log_service.dart';

enum CrmPipelineStage {
  lead('Lead', 0.15),
  qualified('Qualified Lead', 0.35),
  opportunity('Opportunity', 0.55),
  proposal('Proposal Sent', 0.75),
  won('Closed Won', 1.0),
  lost('Closed Lost', 0.0);

  final String label;
  final double defaultWinProbability;
  const CrmPipelineStage(this.label, this.defaultWinProbability);

  static CrmPipelineStage fromName(String raw) {
    return CrmPipelineStage.values.firstWhere(
      (e) => e.name == raw || e.label.toLowerCase() == raw.toLowerCase(),
      orElse: () => CrmPipelineStage.lead,
    );
  }
}

class CrmDealOpportunity {
  final String id;
  final String businessId;
  final String branchId;
  final String leadName;
  final String companyName;
  final String leadSource; // Walk-In | Referral | WhatsApp | Tender | Web
  final double dealValue;
  final String currencyCode;
  final String ownerName;
  CrmPipelineStage stage;
  DateTime? nextFollowUpUtc;
  String lastNote;
  final DateTime createdAtUtc;
  DateTime updatedAtUtc;

  CrmDealOpportunity({
    required this.id,
    required this.businessId,
    this.branchId = 'MAIN',
    required this.leadName,
    required this.companyName,
    this.leadSource = 'Direct',
    required this.dealValue,
    required this.currencyCode,
    required this.ownerName,
    this.stage = CrmPipelineStage.lead,
    this.nextFollowUpUtc,
    this.lastNote = '',
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) : createdAtUtc = (createdAtUtc ?? DateTime.now()).toUtc(),
       updatedAtUtc = (updatedAtUtc ?? DateTime.now()).toUtc();

  double get weightedForecastValue => double.parse(
    (dealValue * stage.defaultWinProbability).toStringAsFixed(2),
  );

  bool get isOpen =>
      stage != CrmPipelineStage.won && stage != CrmPipelineStage.lost;

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'branchId': branchId,
    'leadName': leadName,
    'companyName': companyName,
    'leadSource': leadSource,
    'dealValue': dealValue,
    'currencyCode': currencyCode,
    'ownerName': ownerName,
    'stage': stage.name,
    'nextFollowUpUtc': nextFollowUpUtc?.toIso8601String(),
    'lastNote': lastNote,
    'createdAtUtc': createdAtUtc.toIso8601String(),
    'updatedAtUtc': updatedAtUtc.toIso8601String(),
  };
}

class CrmPipelineAnalytics {
  final int totalDealsCount;
  final int openDealsCount;
  final int wonDealsCount;
  final int lostDealsCount;
  final double openPipelineValue;
  final double weightedForecastValue;
  final double wonRevenueValue;
  final double winConversionRatePercent;
  final String topLeadSource;

  const CrmPipelineAnalytics({
    required this.totalDealsCount,
    required this.openDealsCount,
    required this.wonDealsCount,
    required this.lostDealsCount,
    required this.openPipelineValue,
    required this.weightedForecastValue,
    required this.wonRevenueValue,
    required this.winConversionRatePercent,
    required this.topLeadSource,
  });
}

/// Phase 10.8 (v3.78.0): Enterprise CRM & Sales Funnel Pipeline Engine
class EnterpriseCrmPipelineEngine {
  static const String _boxName = 'enterprise_crm_pipeline_v1';
  static final List<CrmDealOpportunity> _deals = <CrmDealOpportunity>[];

  static List<CrmDealOpportunity> dealsForBusiness(String businessId) {
    final clean = businessId.trim();
    return _deals.where((d) => d.businessId == clean).toList()
      ..sort((a, b) => b.updatedAtUtc.compareTo(a.updatedAtUtc));
  }

  static Future<void> _persist(String businessId) async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box<String>(_boxName)
          : await Hive.openBox<String>(_boxName);
      await box.put(
        businessId.trim(),
        jsonEncode(dealsForBusiness(businessId).map((d) => d.toMap()).toList()),
      );
    } catch (e) {
      // Safe offline/test fallback
    }
  }

  static Future<CrmDealOpportunity> createLead({
    required String businessId,
    String branchId = 'MAIN',
    required String leadName,
    required String companyName,
    String leadSource = 'Direct',
    required double dealValue,
    required String currencyCode,
    required String ownerName,
    DateTime? nextFollowUpUtc,
    String note = '',
  }) async {
    final now = DateTime.now().toUtc();
    final deal = CrmDealOpportunity(
      id: 'CRM-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      branchId: branchId.trim(),
      leadName: leadName.trim(),
      companyName: companyName.trim(),
      leadSource: leadSource.trim(),
      dealValue: dealValue,
      currencyCode: currencyCode.trim(),
      ownerName: ownerName.trim(),
      stage: CrmPipelineStage.lead,
      nextFollowUpUtc: nextFollowUpUtc?.toUtc(),
      lastNote: note.trim(),
      createdAtUtc: now,
      updatedAtUtc: now,
    );
    _deals.insert(0, deal);

    if (nextFollowUpUtc != null) {
      await EnterpriseTaskApprovalEngine.assignTask(
        businessId: businessId,
        branchId: branchId,
        title: 'CRM Follow-Up: ${deal.companyName} (${deal.leadName})',
        assigneeName: ownerName,
        assigneeRole: 'WORKER',
        priority: 'HIGH',
        dueAtUtc: nextFollowUpUtc.toUtc(),
        assignedBy: 'CRM Pipeline',
        actor: EnterpriseGovernanceActor.systemAutomation(
          businessId: businessId,
          branchId: branchId,
          workflowId: 'crm_followup',
          initiatingActorName: ownerName,
        ),
      );
    }

    await AuditLogService.record(
      businessId: businessId,
      actorName: ownerName,
      actorRole: 'SALES',
      action: 'CRM_LEAD_CREATED',
      details:
          'New lead ${deal.companyName} (${deal.leadSource}) • Est. ${deal.currencyCode} ${deal.dealValue.toStringAsFixed(0)}',
    );
    await _persist(businessId);
    return deal;
  }

  static Future<CrmDealOpportunity?> advanceStage({
    required String businessId,
    required String dealId,
    required CrmPipelineStage newStage,
    required String actorName,
    String note = '',
    bool postWonToGeneralLedger = true,
  }) async {
    final idx = _deals.indexWhere(
      (d) => d.businessId == businessId.trim() && d.id == dealId,
    );
    if (idx < 0) return null;
    final deal = _deals[idx];
    final prevStage = deal.stage;
    deal.stage = newStage;
    deal.updatedAtUtc = DateTime.now().toUtc();
    if (note.trim().isNotEmpty) {
      deal.lastNote = note.trim();
    }

    if (newStage == CrmPipelineStage.won &&
        prevStage != CrmPipelineStage.won &&
        postWonToGeneralLedger &&
        deal.dealValue > 0) {
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: businessId,
        reference: 'CRM-WON-${deal.id}',
        description: 'Closed Won Contract: ${deal.companyName}',
        postedBy: actorName,
        lines: [
          JournalLine(
            accountCode: '1100',
            debit: deal.dealValue,
            memo: 'Accounts Receivable (${deal.companyName})',
          ),
          JournalLine(
            accountCode: '4000',
            credit: deal.dealValue,
            memo: 'Sales Revenue (${deal.companyName})',
          ),
        ],
      );
    }

    await AuditLogService.record(
      businessId: businessId,
      actorName: actorName,
      actorRole: 'SALES',
      action: newStage == CrmPipelineStage.won
          ? 'CRM_DEAL_WON'
          : 'CRM_STAGE_UPDATED',
      details: '${deal.companyName}: ${prevStage.label} -> ${newStage.label}',
    );
    await _persist(businessId);
    return deal;
  }

  static CrmPipelineAnalytics analyzePipeline(String businessId) {
    final all = dealsForBusiness(businessId);
    int open = 0;
    int won = 0;
    int lost = 0;
    double openVal = 0.0;
    double weightedVal = 0.0;
    double wonVal = 0.0;
    final sourceCounts = <String, int>{};

    for (final d in all) {
      sourceCounts[d.leadSource] = (sourceCounts[d.leadSource] ?? 0) + 1;
      if (d.stage == CrmPipelineStage.won) {
        won++;
        wonVal += d.dealValue;
      } else if (d.stage == CrmPipelineStage.lost) {
        lost++;
      } else {
        open++;
        openVal += d.dealValue;
        weightedVal += d.weightedForecastValue;
      }
    }

    final closedTotal = won + lost;
    final winRate = closedTotal == 0
        ? (all.isEmpty
              ? 0.0
              : double.parse(((won / all.length) * 100.0).toStringAsFixed(1)))
        : double.parse(((won / closedTotal) * 100.0).toStringAsFixed(1));

    String topSource = 'N/A';
    int maxCount = 0;
    sourceCounts.forEach((src, count) {
      if (count > maxCount) {
        maxCount = count;
        topSource = src;
      }
    });

    return CrmPipelineAnalytics(
      totalDealsCount: all.length,
      openDealsCount: open,
      wonDealsCount: won,
      lostDealsCount: lost,
      openPipelineValue: double.parse(openVal.toStringAsFixed(2)),
      weightedForecastValue: double.parse(weightedVal.toStringAsFixed(2)),
      wonRevenueValue: double.parse(wonVal.toStringAsFixed(2)),
      winConversionRatePercent: winRate,
      topLeadSource: topSource,
    );
  }

  static void resetForTesting() {
    _deals.clear();
  }
}
