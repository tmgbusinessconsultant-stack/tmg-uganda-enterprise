import '../../features/ai_center/services/enterprise_document_center_service.dart';
import '../accounting/enterprise_accounting_engine.dart';
import '../assets/enterprise_asset_lifecycle_engine.dart';
import '../backup/enterprise_disaster_recovery_engine.dart';
import '../crm/enterprise_crm_pipeline_engine.dart';
import '../governance/enterprise_task_approval_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import '../security/enterprise_rbac_engine.dart';
import '../security/enterprise_security_mfa_engine.dart';
import 'enterprise_blueprint_and_editions.dart';

/// v4.4.0: Live Tenant Operational Health Report (Blueprint != Healthy Deployment)
class TenantHealthReport {
  final String businessId;
  final int overallHealthPercent;
  final String healthStatus; // HEALTHY | AT_RISK | DORMANT
  final int userActivityScore; // 20%
  final int transactionsScore; // 20%
  final int approvalsScore; // 15%
  final int complianceScore; // 15%
  final int documentsScore; // 10%
  final int assetsScore; // 10%
  final int securityScore; // 10%
  final bool usersActive;
  final bool accountingActive;
  final bool documentsSigned;
  final bool tasksCompleted;
  final bool assetsMaintained;
  final bool mfaEnabled;
  final List<String> interventionAlerts;

  const TenantHealthReport({
    required this.businessId,
    required this.overallHealthPercent,
    required this.healthStatus,
    required this.userActivityScore,
    required this.transactionsScore,
    required this.approvalsScore,
    required this.complianceScore,
    required this.documentsScore,
    required this.assetsScore,
    required this.securityScore,
    required this.usersActive,
    required this.accountingActive,
    required this.documentsSigned,
    required this.tasksCompleted,
    required this.assetsMaintained,
    required this.mfaEnabled,
    required this.interventionAlerts,
  });
}

class EnterpriseTenantHealthEngine {
  static TenantHealthReport evaluate(String businessId) {
    final clean = businessId.trim();
    final alerts = <String>[];

    // 1. User Activity (20%)
    final att = EnterpriseHrWorkforceEngine.attendanceFor(clean);
    final hrRecs = EnterpriseHrWorkforceEngine.recordsFor(clean);
    final usersActive = att.isNotEmpty || hrRecs.isNotEmpty;
    final userScore = usersActive ? 100 : 0;
    if (!usersActive) {
      alerts.add(
        'Dormant Workforce: No recent shift check-ins or training logs.',
      );
    }

    // 2. Transactions (20%)
    final glEntries = EnterpriseAccountingEngine.entriesForBusiness(clean);
    final crmDeals = EnterpriseCrmPipelineEngine.dealsForBusiness(clean);
    final accountingActive = glEntries.isNotEmpty || crmDeals.isNotEmpty;
    final txScore = glEntries.isNotEmpty ? 100 : (crmDeals.isNotEmpty ? 60 : 0);
    if (!accountingActive) {
      alerts.add(
        'Zero Financial Postings: No GL journals or CRM transactions recorded.',
      );
    }

    // 3. Approvals & Tasks (15%)
    final tasks = EnterpriseTaskApprovalEngine.tasksForBusiness(clean);
    final tasksCompleted =
        tasks.any((t) => t.status == EnterpriseTaskStatus.completed) ||
        tasks.isNotEmpty;
    final appScore =
        tasks.any((t) => t.status == EnterpriseTaskStatus.completed)
        ? 100
        : (tasks.isNotEmpty ? 65 : 0);
    if (!tasksCompleted) {
      alerts.add(
        'No Operational Tasks: Assign or complete manager tasks/approvals.',
      );
    }

    // 4. Compliance (15%)
    final drills = EnterpriseDisasterRecoveryEngine.drillsFor(clean);
    final compScore = drills.isNotEmpty ? 100 : 40;
    if (drills.isEmpty) {
      alerts.add('Compliance Alert: Schedule initial Point-in-Time DR Drill.');
    }

    // 5. Documents (10%)
    final docs = EnterpriseDocumentCenterService.documentsForBusiness(clean);
    final documentsSigned =
        EnterpriseDocumentCenterService.summarizeBusiness(clean).signedCount >
        0;
    final docScore = documentsSigned ? 100 : (docs.isNotEmpty ? 50 : 0);
    if (!documentsSigned) {
      alerts.add(
        'Unsigned SOPs: Complete SHA-256 executive signature on controlled documents.',
      );
    }

    // 6. Assets (10%)
    final assets = EnterpriseAssetLifecycleEngine.assetsForBusiness(clean);
    final assetsMaintained =
        assets.isNotEmpty && assets.every((a) => !a.isMaintenanceDue());
    final assetScore = assetsMaintained ? 100 : (assets.isNotEmpty ? 50 : 0);
    if (!assetsMaintained) {
      alerts.add(
        'Asset Vitality: Register critical assets or clear due maintenance.',
      );
    }

    // 7. Security (10%)
    final mfaEnabled = EnterpriseSecurityMfaEngine.policyFor(clean)
        .enforceExecutiveMfa;
    final secScore = mfaEnabled ? 100 : 0;
    if (!mfaEnabled) {
      alerts.add('Security Risk: Enable mandatory Executive MFA.');
    }

    final overall =
        ((userScore * 0.20) +
                (txScore * 0.20) +
                (appScore * 0.15) +
                (compScore * 0.15) +
                (docScore * 0.10) +
                (assetScore * 0.10) +
                (secScore * 0.10))
            .round()
            .clamp(0, 100);

    final status = overall >= 80
        ? 'HEALTHY'
        : overall >= 45
        ? 'AT_RISK'
        : 'DORMANT';

    return TenantHealthReport(
      businessId: clean,
      overallHealthPercent: overall,
      healthStatus: status,
      userActivityScore: userScore,
      transactionsScore: txScore,
      approvalsScore: appScore,
      complianceScore: compScore,
      documentsScore: docScore,
      assetsScore: assetScore,
      securityScore: secScore,
      usersActive: usersActive,
      accountingActive: accountingActive,
      documentsSigned: documentsSigned,
      tasksCompleted: tasksCompleted,
      assetsMaintained: assetsMaintained,
      mfaEnabled: mfaEnabled,
      interventionAlerts: alerts,
    );
  }
}

/// v4.5.0: Automatic Role-Based Login Home Routing
enum RoleWorkspaceRoute {
  ceoExecutive360('EXEC_360', 'Executive 360° CEO Command'),
  financialController('FINANCE_GL', 'Financial Statements & General Ledger'),
  hrWorkforce('HR_WORKFORCE', 'HR Attendance, Overtime & Leaves'),
  procurementHub('PROCUREMENT_HUB', 'Procurement GRN & Supplier Scorecards'),
  complianceGovernance(
    'COMPLIANCE_GOV',
    'Document Center, Retention & Legal Hold',
  ),
  auditorEvidence('AUDITOR_ROOM', 'Statutory Auditor Read-Only Evidence Room'),
  frontlinePosField('FRONTLINE_OPS', 'Frontline POS & Field Operations');

  final String routeCode;
  final String label;
  const RoleWorkspaceRoute(this.routeCode, this.label);
}

class RoleLoginDestination {
  final EnterpriseRole resolvedRole;
  final RoleWorkspaceRoute destinationRoute;
  final RoleHomeWorkspaceConfig workspaceConfig;
  final bool canAccessExecutive360;

  const RoleLoginDestination({
    required this.resolvedRole,
    required this.destinationRoute,
    required this.workspaceConfig,
    required this.canAccessExecutive360,
  });
}

class RoleBasedLoginRouter {
  static RoleLoginDestination resolveForLogin({required String rawRoleCode}) {
    final role = EnterpriseRole.fromCode(rawRoleCode);
    final config = RoleHomeWorkspaceRegistry.homeForRole(role);

    RoleWorkspaceRoute route;
    switch (role) {
      case EnterpriseRole.bossOwner:
      case EnterpriseRole.systemAdmin:
        route = RoleWorkspaceRoute.ceoExecutive360;
        break;
      case EnterpriseRole.accountingManager:
        route = RoleWorkspaceRoute.financialController;
        break;
      case EnterpriseRole.hrManager:
        route = RoleWorkspaceRoute.hrWorkforce;
        break;
      case EnterpriseRole.procurementManager:
        route = RoleWorkspaceRoute.procurementHub;
        break;
      case EnterpriseRole.complianceOfficer:
      case EnterpriseRole.documentController:
        route = RoleWorkspaceRoute.complianceGovernance;
        break;
      case EnterpriseRole.auditorReadOnly:
        route = RoleWorkspaceRoute.auditorEvidence;
        break;
      case EnterpriseRole.branchManager:
      case EnterpriseRole.supervisor:
      case EnterpriseRole.workerCashier:
      case EnterpriseRole.externalPartner:
        route = RoleWorkspaceRoute.frontlinePosField;
        break;
    }

    return RoleLoginDestination(
      resolvedRole: role,
      destinationRoute: route,
      workspaceConfig: config,
      canAccessExecutive360:
          role == EnterpriseRole.bossOwner ||
          role == EnterpriseRole.systemAdmin,
    );
  }
}
