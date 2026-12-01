import 'package:flutter/material.dart';
import '../../services/platform_core/enterprise_tenant_health_and_routing.dart';
import '../../services/security/enterprise_rbac_engine.dart';
import '../dashboard/widgets/enterprise_accounting_ledger_card.dart';
import '../dashboard/widgets/enterprise_document_center_card.dart';
import '../dashboard/widgets/enterprise_dr_and_field_ops_card.dart';
import '../dashboard/widgets/enterprise_hr_workforce_card.dart';
import '../dashboard/widgets/enterprise_procurement_grn_card.dart';
import '../dashboard/widgets/enterprise_retention_legal_hold_card.dart';

class RoleTailoredWorkspaceScreen extends StatelessWidget {
  final String businessId;
  final String actorName;
  final String roleCode;
  final String currencyCode;

  const RoleTailoredWorkspaceScreen({
    super.key,
    required this.businessId,
    required this.actorName,
    required this.roleCode,
    this.currencyCode = 'QAR',
  });

  @override
  Widget build(BuildContext context) {
    final dest = RoleBasedLoginRouter.resolveForLogin(rawRoleCode: roleCode);
    final health = EnterpriseTenantHealthEngine.evaluate(businessId);

    return Scaffold(
      key: const Key('role_tailored_workspace_screen'),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F294A),
        foregroundColor: Colors.white,
        title: Text(
          '${dest.workspaceConfig.workspaceTitle} (${dest.resolvedRole.label})',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F294A).withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF0F294A).withValues(alpha: 0.16)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, color: Color(0xFF0F294A)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pinned KPIs: ${dest.workspaceConfig.primaryKpis.join(" • ")}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F294A)),
                    ),
                  ),
                  Text(
                    'Tenant Health: ${health.overallHealthPercent}% (${health.healthStatus})',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.teal),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (dest.destinationRoute == RoleWorkspaceRoute.financialController)
              EnterpriseAccountingLedgerCard(
                businessId: businessId,
                bossName: actorName,
                currencyCode: currencyCode,
              )
            else if (dest.destinationRoute == RoleWorkspaceRoute.hrWorkforce)
              EnterpriseHrWorkforceCard(
                businessId: businessId,
                bossName: actorName,
              )
            else if (dest.destinationRoute == RoleWorkspaceRoute.procurementHub)
              EnterpriseProcurementGrnCard(
                businessId: businessId,
                bossName: actorName,
                currencyCode: currencyCode,
              )
            else if (dest.destinationRoute == RoleWorkspaceRoute.complianceGovernance ||
                dest.destinationRoute == RoleWorkspaceRoute.auditorEvidence) ...[
              EnterpriseDocumentCenterCard(
                businessId: businessId,
                bossName: actorName,
                roleCode: dest.resolvedRole.code,
              ),
              const SizedBox(height: 12),
              EnterpriseRetentionLegalHoldCard(
                businessId: businessId,
                bossName: actorName,
              ),
            ] else
              EnterpriseDrAndFieldOpsCard(
                businessId: businessId,
                bossName: actorName,
              ),
          ],
        ),
      ),
    );
  }
}