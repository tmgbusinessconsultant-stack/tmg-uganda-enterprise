// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tmg_components.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/platform_core/enterprise_tenant_health_and_routing.dart';
import '../ai_center/domain/document_permissions.dart';
import '../dashboard/widgets/enterprise_account_treasury_card.dart';
import '../dashboard/widgets/enterprise_accounting_ledger_card.dart';
import '../dashboard/widgets/enterprise_document_center_card.dart';
import '../dashboard/widgets/enterprise_dr_and_field_ops_card.dart';
import '../dashboard/widgets/enterprise_hr_workforce_card.dart';
import '../dashboard/widgets/enterprise_procurement_grn_card.dart';
import '../dashboard/widgets/enterprise_retention_legal_hold_card.dart';

class RoleTailoredWorkspaceScreen extends StatefulWidget {
  final String businessId;
  final String actorName;
  final String roleCode;
  final String? currencyCode;
  final TmgStore? store;
  final TmgUserContext? currentUser;

  const RoleTailoredWorkspaceScreen({
    super.key,
    required this.businessId,
    required this.actorName,
    required this.roleCode,
    this.currencyCode,
    this.store,
    this.currentUser,
  });

  @override
  State<RoleTailoredWorkspaceScreen> createState() =>
      _RoleTailoredWorkspaceScreenState();
}

class _RoleTailoredWorkspaceScreenState
    extends State<RoleTailoredWorkspaceScreen> {
  int _navIndex = 0;

  /// TMG-044: Derives currency from explicit override, business store context, or neutral ISO default.
  String get _resolvedCurrency {
    final explicit = (widget.currencyCode ?? '').trim().toUpperCase();
    if (explicit.isNotEmpty) return explicit;
    final storeCurrency = (widget.store?.currencyCode ?? '')
        .trim()
        .toUpperCase();
    if (storeCurrency.isNotEmpty) return storeCurrency;
    return 'USD';
  }

  /// TMG-047: Resolves verified actor context without fabricating elevated privileges.
  TmgUserContext get _resolvedActor {
    if (widget.currentUser != null) {
      return widget.currentUser!;
    }
    if (widget.store != null) {
      return TmgUserContext.fromStore(widget.store!);
    }
    final normalizedRole = widget.roleCode.trim().toUpperCase();
    return TmgUserContext(
      userId:
          '${widget.businessId}_${normalizedRole}_${widget.actorName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_')}',
      userName: widget.actorName.trim().isEmpty
          ? 'Authenticated User'
          : widget.actorName.trim(),
      roleCode: normalizedRole.isEmpty ? 'WORKER' : normalizedRole,
      businessId: widget.businessId.trim(),
      permissions: TmgUserContext.permissionsForRole(normalizedRole),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanBizId = widget.businessId.trim();
    final actor = _resolvedActor;
    if (cleanBizId.isEmpty || actor.businessId.trim() != cleanBizId) {
      return Scaffold(
        key: const Key('role_tailored_workspace_screen'),
        appBar: AppBar(
          backgroundColor: TmgColors.primaryNavy,
          foregroundColor: TmgColors.onBrand,
          title: const Text('Role Workspace'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(TmgSpacing.lg),
            child: TmgErrorState(
              message: 'Access Denied: Actor tenant scope does not match the requested workspace.',
            ),
          ),
        ),
      );
    }

    final dest = RoleBasedLoginRouter.resolveForLogin(
      rawRoleCode: actor.roleCode,
    );
    final health = EnterpriseTenantHealthEngine.evaluate(cleanBizId);
    final healthColor = health.overallHealthPercent >= 80
        ? TmgColors.positive
        : (health.overallHealthPercent >= 50
              ? TmgColors.warning
              : TmgColors.negative);
    final currency = _resolvedCurrency;

    final primaryRoleModule = switch (dest.destinationRoute) {
      RoleWorkspaceRoute.financialController => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnterpriseAccountTreasuryCard(
            tenantId: cleanBizId,
            accountId: 'EA-$cleanBizId',
            currencyCode: currency,
          ),
          const SizedBox(height: 12),
          EnterpriseAccountingLedgerCard(
            businessId: cleanBizId,
            bossName: actor.userName,
            currencyCode: currency,
            isDemo: widget.store?.activeBusiness.isDemo ?? false,
            canManageAccounting:
                (widget.store?.isOwnerRole ?? false) ||
                (widget.store?.isSupervisorRole ?? false),
          ),
        ],
      ),
      RoleWorkspaceRoute.hrWorkforce => EnterpriseHrWorkforceCard(
        businessId: cleanBizId,
        bossName: actor.userName,
      ),
      RoleWorkspaceRoute.procurementHub => EnterpriseProcurementGrnCard(
        businessId: cleanBizId,
        bossName: actor.userName,
        currencyCode: currency,
      ),
      RoleWorkspaceRoute.complianceGovernance ||
      RoleWorkspaceRoute.auditorEvidence => Column(
        children: [
          EnterpriseDocumentCenterCard(
            businessId: cleanBizId,
            bossName: actor.userName,
            currentUser: actor,
            store: widget.store,
          ),
          const SizedBox(height: TmgSpacing.smd),
          EnterpriseRetentionLegalHoldCard(
            businessId: cleanBizId,
            bossName: actor.userName,
          ),
        ],
      ),
      _ => EnterpriseDrAndFieldOpsCard(
        businessId: cleanBizId,
        bossName: actor.userName,
      ),
    };

    return TmgAdaptiveShell(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: Text(
          '${dest.workspaceConfig.workspaceTitle} (${dest.resolvedRole.label})',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      destinations: const [
        TmgNavDestination(
          label: 'My Workspace',
          icon: Icons.work_outline,
          selectedIcon: Icons.work,
        ),
        TmgNavDestination(
          label: 'Documents & Compliance',
          icon: Icons.folder_special_outlined,
          selectedIcon: Icons.folder_special,
        ),
      ],
      selectedIndex: _navIndex,
      onDestinationSelected: (idx) => setState(() => _navIndex = idx),
      body: SingleChildScrollView(
        key: const Key('role_tailored_workspace_screen'),
        padding: const EdgeInsets.all(TmgSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TmgEnterprisePageHeader(
                  title: dest.workspaceConfig.workspaceTitle,
                  subtitle:
                      'Actor: ${actor.userName} (${actor.roleCode}) • Currency: $currency',
                  contextChips: [
                    TmgStatusBadge(
                      label:
                          'Tenant Health: ${health.overallHealthPercent}% (${health.healthStatus})',
                      tone: health.overallHealthPercent >= 80
                          ? TmgBadgeTone.positive
                          : health.overallHealthPercent >= 50
                          ? TmgBadgeTone.warning
                          : TmgBadgeTone.negative,
                    ),
                    TmgStatusBadge(
                      label: dest.resolvedRole.label,
                      tone: TmgBadgeTone.info,
                    ),
                  ],
                ),
                const SizedBox(height: TmgSpacing.md),

                // TMG-045: Contextual KPI Cards instead of flat text chips
                LayoutBuilder(
                  builder: (context, constraints) {
                    final kpis = dest.workspaceConfig.primaryKpis;
                    final cols = constraints.maxWidth >= 900
                        ? 3
                        : constraints.maxWidth >= 520
                        ? 2
                        : 1;
                    const gap = TmgSpacing.smd;
                    final cardW =
                        (constraints.maxWidth - (cols - 1) * gap) / cols;

                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        SizedBox(
                          width: cardW,
                          child: TmgKpiCard(
                            label: 'TENANT GOVERNANCE HEALTH',
                            value: '${health.overallHealthPercent}%',
                            valueColor: healthColor,
                            deltaLabel: health.healthStatus,
                            deltaGood: health.overallHealthPercent >= 80,
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: TmgKpiCard(
                            label: 'REPORTING CURRENCY',
                            value: currency,
                            deltaLabel: 'Business-context derived',
                            deltaGood: true,
                          ),
                        ),
                        if (kpis.isNotEmpty)
                          SizedBox(
                            width: cardW,
                            child: TmgKpiCard(
                              label: 'PRIMARY FOCUS METRIC',
                              value: kpis.first,
                              deltaLabel: kpis.length > 1
                                  ? '+${kpis.length - 1} tracked KPIs'
                                  : 'Active role scope',
                              deltaGood: true,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: TmgSpacing.md),

                if (_navIndex == 0)
                  primaryRoleModule
                else ...[
                  EnterpriseDocumentCenterCard(
                    businessId: cleanBizId,
                    bossName: actor.userName,
                    currentUser: actor,
                    store: widget.store,
                  ),
                  const SizedBox(height: TmgSpacing.smd),
                  EnterpriseRetentionLegalHoldCard(
                    businessId: cleanBizId,
                    bossName: actor.userName,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
