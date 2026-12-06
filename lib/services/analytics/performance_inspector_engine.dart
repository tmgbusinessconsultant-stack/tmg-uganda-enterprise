import '../../core/constants/business_types.dart';
import '../../core/utils/currency_service.dart';
import '../../features/enterprise/bos_enterprise_workspace_screen.dart';
import '../assets/asset_maintenance_engine.dart';
import '../customers/crm_pipeline_engine.dart';
import '../governance/approval_workflow_engine.dart';
import '../offline/tmg_store.dart';

enum InspectorSeverity { critical, warning, opportunity }

class InspectorVerdict {
  final String id;
  final InspectorSeverity severity;
  final String headline;
  final String diagnosis;
  final String recommendation;
  final String financialImpactLabel;
  final String marketplaceActionLabel;
  final String marketplaceIntent;
  final String documentActionLabel;
  final String documentIntent;
  final BosEnterpriseTab? deepLinkTab;
  final String? deepLinkPrimaryLabel;
  final String? prefillItemName;
  final int? prefillQty;
  final double? prefillUnitCost;
  final String? prefillAssetId;
  final String? prefillLeadId;
  const InspectorVerdict({
    required this.id,
    required this.severity,
    required this.headline,
    required this.diagnosis,
    required this.recommendation,
    required this.financialImpactLabel,
    required this.marketplaceActionLabel,
    required this.marketplaceIntent,
    required this.documentActionLabel,
    required this.documentIntent,
    this.deepLinkTab,
    this.deepLinkPrimaryLabel,
    this.prefillItemName,
    this.prefillQty,
    this.prefillUnitCost,
    this.prefillAssetId,
    this.prefillLeadId,
  });
}

class PerformanceInspectorEngine {
  static List inspect(TmgStore store) {
    final biz = store.activeBusiness;
    final sector = biz.businessType;
    final curr = biz.currencyCode;
    final verdicts = [];
    final pendingApprovals = ApprovalWorkflowEngine.requestsForBusiness(biz.id)
        .where((a) => a.status == ApprovalDecisionStatus.pending)
        .toList();
    if (pendingApprovals.isNotEmpty) {
      final totalApr = pendingApprovals.fold<double>(0, (s, a) => s + a.amount);
      verdicts.add(
        InspectorVerdict(
          id: 'governance_pending_${pendingApprovals.length}',
          severity: InspectorSeverity.critical,
          headline:
              '${pendingApprovals.length} approval(s) waiting for sign-off',
          diagnosis:
              'High-value operational requests totaling ${CurrencyService.format(totalApr, curr)} are paused pending Owner/Supervisor approval.',
          recommendation: 'Review and approve or reject pending requests in the Governance Approval Queue.',
          financialImpactLabel: CurrencyService.format(totalApr, curr),
          marketplaceActionLabel: 'Review Queue',
          marketplaceIntent: 'review_approvals',
          documentActionLabel: 'Log Audit Reminder',
          documentIntent: 'audit_report',
          deepLinkTab: BosEnterpriseTab.approvals,
          deepLinkPrimaryLabel: 'Review Now',
        ),
      );
    }
    final lowStockItems = store.allCatalogItems
        .where(
          (item) =>
              item.businessId == biz.id &&
              item.trackStock &&
              item.stockQty <= item.reorderLevel,
        )
        .toList();
    if (lowStockItems.isNotEmpty) {
      final topItem = lowStockItems.first;
      final suggestedQty = (topItem.reorderLevel * 3).clamp(10, 500);
      final estCost = CurrencyService.format(
        suggestedQty * topItem.costPriceUGX,
        curr,
      );
      verdicts.add(
        InspectorVerdict(
          id: 'stock_runway_${topItem.id}',
          severity: topItem.stockQty <= 0
              ? InspectorSeverity.critical
              : InspectorSeverity.warning,
          headline: '${topItem.name} stock at ${topItem.stockQty} units',
          diagnosis:
              '${lowStockItems.length} item(s) are at or below reorder threshold, risking lost daily sales.',
          recommendation:
              'Recommended reorder: $suggestedQty units of ${topItem.name} (Est. $estCost).',
          financialImpactLabel: 'Est. Reorder: $estCost',
          marketplaceActionLabel: 'Find Supplier',
          marketplaceIntent: 'find_supplier',
          documentActionLabel: 'Generate Purchase Order',
          documentIntent: 'purchase_order',
          deepLinkTab: BosEnterpriseTab.procurement,
          deepLinkPrimaryLabel: 'Create Purchase Order',
          prefillItemName: topItem.name,
          prefillQty: suggestedQty,
          prefillUnitCost: topItem.costPriceUGX,
        ),
      );
    }
    final assetsDue = AssetMaintenanceEngine.assetsForBusiness(biz.id)
        .where(
          (a) =>
              a.status == AssetOperationalStatus.underMaintenance ||
              a.status == AssetOperationalStatus.outOfService ||
              a.isServiceOverdue,
        )
        .toList();
    if (assetsDue.isNotEmpty) {
      final topAsset = assetsDue.first;
      verdicts.add(
        InspectorVerdict(
          id: 'asset_service_${topAsset.id}',
          severity: topAsset.status == AssetOperationalStatus.outOfService
              ? InspectorSeverity.critical
              : InspectorSeverity.warning,
          headline: '${topAsset.name} requires maintenance attention',
          diagnosis:
              '${assetsDue.length} operational asset(s) are overdue for service or under maintenance.',
          recommendation:
              'Open or complete a maintenance work order on ${topAsset.assetCode} (${topAsset.name}) to prevent downtime.',
          financialImpactLabel: '${assetsDue.length} Asset(s) Due',
          marketplaceActionLabel: 'Find Technician',
          marketplaceIntent: 'find_technician',
          documentActionLabel: 'Log Maintenance Alert',
          documentIntent: 'audit_report',
          deepLinkTab: BosEnterpriseTab.assets,
          deepLinkPrimaryLabel: 'Schedule Maintenance',
          prefillAssetId: topAsset.id,
        ),
      );
    }
    final openLeads = CrmPipelineEngine.opportunitiesForBusiness(biz.id)
        .where((l) => !l.isWon && l.stage != CrmLeadStage.lost)
        .toList();
    if (openLeads.isNotEmpty) {
      final topLead = openLeads.first;
      final pipelineVal = openLeads.fold<double>(
        0,
        (s, l) => s + l.estimatedValue,
      );
      verdicts.add(
        InspectorVerdict(
          id: 'crm_followup_${topLead.id}',
          severity: InspectorSeverity.opportunity,
          headline: '${openLeads.length} open CRM lead(s) ready for follow-up',
          diagnosis:
              'Top prospect ${topLead.contactName} (${CurrencyService.format(topLead.estimatedValue, curr)}) is in ${topLead.stage.label} stage.',
          recommendation:
              'Send a WhatsApp quotation or convert ${topLead.contactName} into a paying customer.',
          financialImpactLabel:
              'Pipeline: ${CurrencyService.format(pipelineVal, curr)}',
          marketplaceActionLabel: 'Open CRM',
          marketplaceIntent: 'open_crm',
          documentActionLabel: 'Generate Proposal Brief',
          documentIntent: 'audit_report',
          deepLinkTab: BosEnterpriseTab.crm,
          deepLinkPrimaryLabel: 'Follow Up Lead',
          prefillLeadId: topLead.id,
        ),
      );
    }
    final debtors =
        store.allCustomers
            .where((c) => c.businessId == biz.id && c.creditBalanceUGX > 0)
            .toList()
          ..sort((a, b) => b.creditBalanceUGX.compareTo(a.creditBalanceUGX));
    if (debtors.isNotEmpty) {
      final totalOwed = debtors.fold<double>(
        0,
        (sum, c) => sum + c.creditBalanceUGX,
      );
      final topDebtor = debtors.first;
      verdicts.add(
        InspectorVerdict(
          id: 'debt_collection_${topDebtor.id}',
          severity: InspectorSeverity.warning,
          headline:
              '${debtors.length} customer(s) owe ${CurrencyService.format(totalOwed, curr)}',
          diagnosis:
              'Highest balance: ${topDebtor.name} (${CurrencyService.format(topDebtor.creditBalanceUGX, curr)}). Uncollected credit ties up working capital.',
          recommendation: 'Send WhatsApp/SMS payment reminder and issue an itemized customer statement or payment plan.',
          financialImpactLabel:
              'At Risk: ${CurrencyService.format(totalOwed, curr)}',
          marketplaceActionLabel: 'Offer Online Pay Link',
          marketplaceIntent: 'find_buyers',
          documentActionLabel: 'Generate Statement & Plan',
          documentIntent: 'debt_statement',
        ),
      );
    }
    switch (sector) {
      case BusinessType.restaurant:
        verdicts.add(
          InspectorVerdict(
            id: 'sector_restaurant_prime',
            severity: InspectorSeverity.opportunity,
            headline: 'Kitchen Prime Cost & Late-Shift Batch Control',
            diagnosis: 'Late-evening batch over-cooking and unapproved voids are the #1 silent margin drain in food service.',
            recommendation: 'Switch to made-to-order prep for slow dishes after 8:00 PM and enforce PIN approval on every voided order.',
            financialImpactLabel: 'Target Food Cost < 32%',
            marketplaceActionLabel: 'Find Food Suppliers',
            marketplaceIntent: 'find_supplier',
            documentActionLabel: 'Generate Wastage & Void Audit',
            documentIntent: 'audit_report',
          ),
        );
        break;
      case BusinessType.water:
        verdicts.add(
          InspectorVerdict(
            id: 'sector_water_nrw',
            severity: InspectorSeverity.opportunity,
            headline: 'Zone Collection Efficiency & Non-Revenue Water Check',
            diagnosis: 'Unbilled meter readings and delayed leak repairs reduce monthly utility cash recovery.',
            recommendation: 'Dispatch field collectors to overdue meters first and assign certified plumbers to open leak tickets.',
            financialImpactLabel: 'Target Collection > 92%',
            marketplaceActionLabel: 'Find Certified Technician',
            marketplaceIntent: 'find_technician',
            documentActionLabel: 'Generate Arrears Statements',
            documentIntent: 'debt_statement',
          ),
        );
        break;
      case BusinessType.agriculture:
        verdicts.add(
          InspectorVerdict(
            id: 'sector_agri_yield',
            severity: InspectorSeverity.opportunity,
            headline: 'Input-to-Harvest ROI & Direct Off-Taker Matching',
            diagnosis: 'Selling at farm-gate to middlemen reduces net seasonal margin by 15%–25%.',
            recommendation: 'Compare feed/fertilizer spend against weekly output and list ready harvest bags directly for institutional buyers.',
            financialImpactLabel: '+18% Direct Buyer Margin',
            marketplaceActionLabel: 'Find Buyers',
            marketplaceIntent: 'find_buyers',
            documentActionLabel: 'Generate Harvest & Buyer Invoice',
            documentIntent: 'debt_statement',
          ),
        );
        break;
      default:
        final cfg =
            BusinessTypeConfig.configs[sector] ??
            BusinessTypeConfig.configs[BusinessType.retail]!;
        verdicts.add(
          InspectorVerdict(
            id: 'sector_general_${sector.name}',
            severity: InspectorSeverity.opportunity,
            headline: '${cfg.title}: ${cfg.consultingKPIs.first}',
            diagnosis:
                'Tracking daily ${cfg.unitLabel.toLowerCase()} against expenses keeps net margin visible in real time.',
            recommendation:
                'Review your top-performing ${cfg.itemLabel.toLowerCase()} lines and lock in verified supplier pricing.',
            financialImpactLabel: '100% Real-Time Visibility',
            marketplaceActionLabel: 'Find Supplier',
            marketplaceIntent: 'find_supplier',
            documentActionLabel: 'Generate Executive Audit PDF',
            documentIntent: 'audit_report',
          ),
        );
    }
    return verdicts;
  }
}
