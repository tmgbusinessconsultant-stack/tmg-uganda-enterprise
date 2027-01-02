// F3 family: docs/families/F3.md
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/tmg_components.dart';
import '../../services/accounts/enterprise_account_ledger_service.dart';
import '../../services/hr/enterprise_hr_workforce_engine.dart';
import '../../services/offline/tmg_store.dart';
import '../../services/platform_core/enterprise_tenant_health_and_routing.dart';
import '../../services/security/enterprise_rbac_engine.dart';
import '../../services/security/enterprise_role_lifecycle_service.dart';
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

  String get _resolvedCurrency {
    final explicit = (widget.currencyCode ?? '').trim().toUpperCase();
    if (explicit.isNotEmpty) return explicit;
    final storeCurrency = (widget.store?.currencyCode ?? '')
        .trim()
        .toUpperCase();
    if (storeCurrency.isNotEmpty) return storeCurrency;
    return 'USD';
  }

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

  List<TmgNavDestination> _destinationsForRole(
    EnterpriseRole role,
    RoleWorkspaceRoute route,
  ) {
    if (role == EnterpriseRole.documentController) {
      return const [
        TmgNavDestination(
          label: 'Document Register',
          icon: Icons.folder_copy_outlined,
          selectedIcon: Icons.folder_copy,
        ),
        TmgNavDestination(
          label: 'Retention & Legal Holds',
          icon: Icons.gavel_outlined,
          selectedIcon: Icons.gavel,
        ),
      ];
    }
    return switch (route) {
      RoleWorkspaceRoute.hrWorkforce => const [
        TmgNavDestination(
          label: 'HR Operations',
          icon: Icons.groups_outlined,
          selectedIcon: Icons.groups,
        ),
        TmgNavDestination(
          label: 'HR Policies & Docs',
          icon: Icons.badge_outlined,
          selectedIcon: Icons.badge,
        ),
      ],
      RoleWorkspaceRoute.financialController => const [
        TmgNavDestination(
          label: 'Treasury & Settlements',
          icon: Icons.account_balance_outlined,
          selectedIcon: Icons.account_balance,
        ),
        TmgNavDestination(
          label: 'General Ledger',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
        ),
      ],
      RoleWorkspaceRoute.procurementHub => const [
        TmgNavDestination(
          label: 'Procurement & GRN',
          icon: Icons.local_shipping_outlined,
          selectedIcon: Icons.local_shipping,
        ),
        TmgNavDestination(
          label: 'Supplier Contracts',
          icon: Icons.handshake_outlined,
          selectedIcon: Icons.handshake,
        ),
      ],
      RoleWorkspaceRoute.auditorEvidence => const [
        TmgNavDestination(
          label: 'Audit Evidence',
          icon: Icons.fact_check_outlined,
          selectedIcon: Icons.fact_check,
        ),
        TmgNavDestination(
          label: 'Retention & Holds',
          icon: Icons.policy_outlined,
          selectedIcon: Icons.policy,
        ),
      ],
      RoleWorkspaceRoute.complianceGovernance => const [
        TmgNavDestination(
          label: 'Compliance Control',
          icon: Icons.verified_user_outlined,
          selectedIcon: Icons.verified_user,
        ),
        TmgNavDestination(
          label: 'Retention & Legal Holds',
          icon: Icons.gavel_outlined,
          selectedIcon: Icons.gavel,
        ),
      ],
      _ => const [
        TmgNavDestination(
          label: 'Operations Hub',
          icon: Icons.work_outline,
          selectedIcon: Icons.work,
        ),
        TmgNavDestination(
          label: 'SOP & Compliance',
          icon: Icons.folder_special_outlined,
          selectedIcon: Icons.folder_special,
        ),
      ],
    };
  }

  String _workspaceTitleForRole(EnterpriseRole role, RoleWorkspaceRoute route) {
    if (role == EnterpriseRole.documentController) {
      return 'Document Control & Records Center';
    }
    return switch (route) {
      RoleWorkspaceRoute.hrWorkforce => 'Human Resources & Workforce Workplace',
      RoleWorkspaceRoute.financialController =>
        'Finance, Treasury & General Ledger Workplace',
      RoleWorkspaceRoute.procurementHub =>
        'Procurement, Suppliers & GRN Workplace',
      RoleWorkspaceRoute.auditorEvidence =>
        'Statutory Audit & Read-Only Evidence Workplace',
      RoleWorkspaceRoute.complianceGovernance =>
        'Compliance & Enterprise Governance Workplace',
      _ => 'Frontline & Branch Operations Workplace',
    };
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
    final resolvedRole = dest.resolvedRole;
    final assignedRecord = EnterpriseRoleLifecycleService.recordForWorker(
      businessId: cleanBizId,
      workerId: actor.userId,
    );
    final department =
        assignedRecord?.department ??
        EnterpriseRoleLifecycleService.defaultDepartmentForRole(resolvedRole);
    final workplaceTitle = _workspaceTitleForRole(
      resolvedRole,
      dest.destinationRoute,
    );
    final destinations = _destinationsForRole(
      resolvedRole,
      dest.destinationRoute,
    );
    final activeNavIndex = _navIndex.clamp(0, destinations.length - 1);

    final health = EnterpriseTenantHealthEngine.evaluate(cleanBizId);
    final healthColor = health.overallHealthPercent >= 80
        ? TmgColors.positive
        : (health.overallHealthPercent >= 50
              ? TmgColors.warning
              : TmgColors.negative);
    final currency = _resolvedCurrency;

    final hrSummary = EnterpriseHrWorkforceEngine.summarize(cleanBizId);
    EnterpriseAccountBalanceProjection? treasuryProj;
    String treasuryState = 'PROVISIONED';
    try {
      treasuryProj = EnterpriseAccountLedgerService.projectBalance(
        tenantId: cleanBizId,
        accountId: 'EA-$cleanBizId',
      );
    } on StateError catch (e) {
      treasuryProj = null;
      treasuryState = e.message.toLowerCase().contains('not found')
          ? 'NOT_CONFIGURED'
          : 'UNAVAILABLE';
    } catch (_) {
      treasuryProj = null;
      treasuryState = 'UNAVAILABLE';
    }

    final String roleKpiLabel;
    final String roleKpiValue;
    final String roleKpiDelta;
    switch (dest.destinationRoute) {
      case RoleWorkspaceRoute.hrWorkforce:
        roleKpiLabel = 'PENDING LEAVE REQUESTS';
        roleKpiValue = '${hrSummary.pendingLeavesCount}';
        roleKpiDelta =
            '${hrSummary.attendanceLogsCount} shifts \u2022 ${hrSummary.totalOvertimeHours}h OT';
      case RoleWorkspaceRoute.financialController:
        roleKpiLabel = 'AVAILABLE TREASURY ($currency)';
        if (treasuryProj != null) {
          roleKpiValue = (treasuryProj.availableMinor / 100.0).toStringAsFixed(
            2,
          );
          roleKpiDelta =
              'Withdrawable: ${(treasuryProj.withdrawableMinor / 100.0).toStringAsFixed(2)} $currency';
        } else if (treasuryState == 'NOT_CONFIGURED') {
          roleKpiValue = 'NOT CONFIGURED';
          roleKpiDelta = 'Enterprise treasury account not provisioned';
        } else {
          roleKpiValue = 'UNAVAILABLE';
          roleKpiDelta = 'Ledger verification required';
        }
      case RoleWorkspaceRoute.complianceGovernance:
      case RoleWorkspaceRoute.auditorEvidence:
        roleKpiLabel = resolvedRole == EnterpriseRole.documentController
            ? 'CONTROLLED DOCUMENT SCOPE'
            : 'GOVERNANCE & AUDIT STATUS';
        roleKpiValue = resolvedRole == EnterpriseRole.auditorReadOnly
            ? 'READ-ONLY'
            : 'ACTIVE';
        roleKpiDelta = '$department \u2022 Tenant Isolated';
      default:
        roleKpiLabel = 'DEPARTMENT SCOPE';
        roleKpiValue = department;
        roleKpiDelta = '${resolvedRole.label} active session';
    }

    Widget buildTabBody() {
      if (resolvedRole == EnterpriseRole.documentController) {
        if (activeNavIndex == 0) {
          return EnterpriseDocumentCenterCard(
            businessId: cleanBizId,
            bossName: actor.userName,
            currentUser: actor,
            store: widget.store,
          );
        }
        return EnterpriseRetentionLegalHoldCard(
          businessId: cleanBizId,
          bossName: actor.userName,
        );
      }

      switch (dest.destinationRoute) {
        case RoleWorkspaceRoute.hrWorkforce:
          if (activeNavIndex == 0) {
            return EnterpriseHrWorkforceCard(
              businessId: cleanBizId,
              bossName: actor.userName,
              store: widget.store,
              actorRole: resolvedRole.code,
            );
          }
          return EnterpriseDocumentCenterCard(
            businessId: cleanBizId,
            bossName: actor.userName,
            currentUser: actor,
            store: widget.store,
          );
        case RoleWorkspaceRoute.financialController:
          if (activeNavIndex == 0) {
            return EnterpriseAccountTreasuryCard(
              tenantId: cleanBizId,
              accountId: 'EA-$cleanBizId',
              currencyCode: currency,
            );
          }
          return EnterpriseAccountingLedgerCard(
            businessId: cleanBizId,
            bossName: actor.userName,
            currencyCode: currency,
            isDemo: widget.store?.activeBusiness.isDemo ?? false,
            canManageAccounting: EnterpriseRbacEngine.canPerform(
              businessId: cleanBizId,
              role: resolvedRole,
              module: EnterpriseModule.accountingGl,
              action: PermissionAction.create,
            ),
          );
        case RoleWorkspaceRoute.procurementHub:
          if (activeNavIndex == 0) {
            return EnterpriseProcurementGrnCard(
              businessId: cleanBizId,
              bossName: actor.userName,
              currencyCode: currency,
            );
          }
          return EnterpriseDocumentCenterCard(
            businessId: cleanBizId,
            bossName: actor.userName,
            currentUser: actor,
            store: widget.store,
          );
        case RoleWorkspaceRoute.complianceGovernance:
        case RoleWorkspaceRoute.auditorEvidence:
          if (activeNavIndex == 0) {
            return EnterpriseDocumentCenterCard(
              businessId: cleanBizId,
              bossName: actor.userName,
              currentUser: actor,
              store: widget.store,
            );
          }
          return EnterpriseRetentionLegalHoldCard(
            businessId: cleanBizId,
            bossName: actor.userName,
          );
        default:
          if (activeNavIndex == 0) {
            return EnterpriseDrAndFieldOpsCard(
              businessId: cleanBizId,
              bossName: actor.userName,
            );
          }
          return EnterpriseDocumentCenterCard(
            businessId: cleanBizId,
            bossName: actor.userName,
            currentUser: actor,
            store: widget.store,
          );
      }
    }

    return TmgAdaptiveShell(
      appBar: AppBar(
        backgroundColor: TmgColors.primaryNavy,
        foregroundColor: TmgColors.onBrand,
        title: Text(
          '$workplaceTitle (${resolvedRole.label})',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      destinations: destinations,
      selectedIndex: activeNavIndex,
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
                  title: workplaceTitle,
                  subtitle:
                      '${actor.userName} \u2022 Department: $department \u2022 Role: ${resolvedRole.label}',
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
                    TmgStatusBadge(label: currency, tone: TmgBadgeTone.info),
                  ],
                ),
                const SizedBox(height: TmgSpacing.md),
                LayoutBuilder(
                  builder: (context, constraints) {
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
                            label: roleKpiLabel,
                            value: roleKpiValue,
                            deltaLabel: roleKpiDelta,
                            deltaGood: true,
                          ),
                        ),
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
                            label: 'ACTIVE DEPARTMENT & SCOPE',
                            value: department,
                            deltaLabel:
                                '${EnterpriseRbacEngine.grantedPermissionsCount(cleanBizId, resolvedRole)} authorized permissions',
                            deltaGood: true,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: TmgSpacing.md),
                buildTabBody(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
