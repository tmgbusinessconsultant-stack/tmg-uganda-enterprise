// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';

import '../../services/platform_core/enterprise_tenant_health_and_routing.dart';
import '../dashboard/widgets/enterprise_accounting_ledger_card.dart';
import '../dashboard/widgets/enterprise_document_center_card.dart';
import '../dashboard/widgets/enterprise_dr_and_field_ops_card.dart';
import '../dashboard/widgets/enterprise_hr_workforce_card.dart';
import '../dashboard/widgets/enterprise_procurement_grn_card.dart';
import '../dashboard/widgets/enterprise_retention_legal_hold_card.dart';

import '../../core/theme/app_theme.dart';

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
    final healthColor = health.overallHealthPercent >= 80
        ? const Color(0xFF15803D)
        : (health.overallHealthPercent >= 50
              ? const Color(0xFFB45309)
              : const Color(0xFFB91C1C));

    return Scaffold(
      key: const Key('role_tailored_workspace_screen'),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F294A),
        foregroundColor: TmgColors.onBrand,
        elevation: 1,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${dest.workspaceConfig.workspaceTitle} (${dest.resolvedRole.label})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '$actorName \u2022 Currency: $currencyCode',
              style: const TextStyle(
                fontSize: 11,
                color: TmgColors.onBrandMuted,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: TmgColors.onBrand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: TmgColors.onBrand54),
                ),
                child: Text(
                  'Health: ${health.overallHealthPercent}%',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: TmgColors.executiveGold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 20,
                            color: Color(0xFF0F294A),
                          ),
                          Text(
                            'Pinned KPIs: ${dest.workspaceConfig.primaryKpis.join(" \u2022 ")}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F294A),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: healthColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: healthColor.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              'Tenant Health: ${health.overallHealthPercent}% (${health.healthStatus})',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: healthColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (dest.workspaceConfig.primaryKpis.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: dest.workspaceConfig.primaryKpis
                              .map(
                                (kpi) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TmgColors.onBrand,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    kpi,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (dest.destinationRoute ==
                    RoleWorkspaceRoute.financialController)
                  EnterpriseAccountingLedgerCard(
                    businessId: businessId,
                    bossName: actorName,
                    currencyCode: currencyCode,
                  )
                else if (dest.destinationRoute ==
                    RoleWorkspaceRoute.hrWorkforce)
                  EnterpriseHrWorkforceCard(
                    businessId: businessId,
                    bossName: actorName,
                  )
                else if (dest.destinationRoute ==
                    RoleWorkspaceRoute.procurementHub)
                  EnterpriseProcurementGrnCard(
                    businessId: businessId,
                    bossName: actorName,
                    currencyCode: currencyCode,
                  )
                else if (dest.destinationRoute ==
                        RoleWorkspaceRoute.complianceGovernance ||
                    dest.destinationRoute ==
                        RoleWorkspaceRoute.auditorEvidence) ...[
                  EnterpriseDocumentCenterCard(
                    businessId: businessId,
                    bossName: actorName,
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
        ),
      ),
    );
  }
}
