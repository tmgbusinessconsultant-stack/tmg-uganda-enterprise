import '../../features/ai_center/services/enterprise_document_center_service.dart';
import '../../models/business_model.dart';
import '../accounting/enterprise_accounting_engine.dart';
import '../assets/enterprise_asset_lifecycle_engine.dart';
import '../crm/enterprise_crm_pipeline_engine.dart';
import '../governance/enterprise_task_approval_engine.dart';
import '../governance/executive_operations_intelligence_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import '../notifications/enterprise_notification_center_engine.dart';
import '../portal/external_partner_portal_engine.dart';
import '../procurement/enterprise_procurement_intelligence_service.dart';

class Executive360Snapshot {
  final String businessId;
  final String businessName;
  final String currencyCode;
  final double recognizedRevenue;
  final double netMarginPercent;
  final double netCashPosition;
  final double openPipelineValue;
  final double weightedForecastValue;
  final double totalAssetNetBookValue;
  final int enterpriseComplianceScore;
  final int openApprovalsAndTasks;
  final int unreadNotificationsCount;
  final int signedDocumentsCount;
  final double hrAverageRating;
  final double supplierAverageScore;
  final int activePartnerSessionsCount;

  const Executive360Snapshot({
    required this.businessId,
    required this.businessName,
    required this.currencyCode,
    required this.recognizedRevenue,
    required this.netMarginPercent,
    required this.netCashPosition,
    required this.openPipelineValue,
    required this.weightedForecastValue,
    required this.totalAssetNetBookValue,
    required this.enterpriseComplianceScore,
    required this.openApprovalsAndTasks,
    required this.unreadNotificationsCount,
    required this.signedDocumentsCount,
    required this.hrAverageRating,
    required this.supplierAverageScore,
    required this.activePartnerSessionsCount,
  });

  String toCeoBriefingText() {
    return '''
TMG ENTERPRISE — EXECUTIVE 360° CEO BRIEFING ($businessName)
1. Finance: Revenue $currencyCode ${recognizedRevenue.toStringAsFixed(0)} | Net Margin $netMarginPercent% | Net Cash $currencyCode ${netCashPosition.toStringAsFixed(0)}
2. Growth (CRM): Open Pipeline $currencyCode ${openPipelineValue.toStringAsFixed(0)} | Weighted Forecast $currencyCode ${weightedForecastValue.toStringAsFixed(0)}
3. Assets & Supply: Fixed Asset NBV $currencyCode ${totalAssetNetBookValue.toStringAsFixed(0)} | Supplier Score $supplierAverageScore/100
4. Workforce & Docs: HR Avg Rating $hrAverageRating/5.0 | E-Signed Docs $signedDocumentsCount | Partner Portals $activePartnerSessionsCount
5. Governance & Action Queue: Compliance Score $enterpriseComplianceScore/100 | Open Approvals/Tasks $openApprovalsAndTasks | Unread Alerts $unreadNotificationsCount
'''
        .trim();
  }
}

/// Phase 11.3 (v3.83.0): Cross-Module Executive 360° CEO Command Engine
class Executive360CommandEngine {
  static Future<Executive360Snapshot> evaluate({
    required String businessId,
    required String businessName,
    required String currencyCode,
    required List<BranchModel> branches,
  }) async {
    final pnl = EnterpriseAccountingEngine.generateIncomeStatement(businessId);
    final cf = EnterpriseAccountingEngine.generateCashFlowStatement(businessId);
    final crm = EnterpriseCrmPipelineEngine.analyzePipeline(businessId);
    final assets = EnterpriseAssetLifecycleEngine.summarize(businessId);
    final ops = await ExecutiveOperationsIntelligenceEngine.evaluate(
      businessId: businessId,
      branches: branches,
    );
    final tasksSummary = EnterpriseTaskApprovalEngine.summarize(businessId);
    final unreadAlerts = EnterpriseNotificationCenterEngine.unreadCount(
      businessId,
    );
    final docsSummary = EnterpriseDocumentCenterService.summarizeBusiness(
      businessId,
    );
    final hrSummary = EnterpriseHrWorkforceEngine.summarize(businessId);
    final suppliers =
        EnterpriseProcurementIntelligenceService.evaluateSuppliers(businessId);
    final activePortals = ExternalPartnerPortalEngine.sessionsForBusiness(
      businessId,
    ).where((s) => s.isActive()).length;

    final avgSupScore = suppliers.isEmpty
        ? 100.0
        : double.parse(
            (suppliers.fold<int>(0, (s, c) => s + c.overallScore) /
                    suppliers.length)
                .toStringAsFixed(1),
          );

    return Executive360Snapshot(
      businessId: businessId,
      businessName: businessName,
      currencyCode: currencyCode,
      recognizedRevenue: pnl.totalRevenue,
      netMarginPercent: pnl.netMarginPercent,
      netCashPosition: cf.netCashFlow,
      openPipelineValue: crm.openPipelineValue,
      weightedForecastValue: crm.weightedForecastValue,
      totalAssetNetBookValue: assets.totalNetBookValue,
      enterpriseComplianceScore: ops.enterpriseHealthScore,
      openApprovalsAndTasks:
          tasksSummary.openTasksCount +
          tasksSummary.escalatedTasksCount +
          tasksSummary.pendingApprovalsCount,
      unreadNotificationsCount: unreadAlerts,
      signedDocumentsCount: docsSummary.signedCount,
      hrAverageRating: hrSummary.averagePerformanceRating,
      supplierAverageScore: avgSupScore,
      activePartnerSessionsCount: activePortals,
    );
  }
}
