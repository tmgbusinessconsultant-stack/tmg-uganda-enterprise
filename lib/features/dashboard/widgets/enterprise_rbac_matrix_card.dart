import 'package:flutter/material.dart';

import '../../../services/security/enterprise_rbac_engine.dart';

import '../../../core/theme/app_theme.dart';

class EnterpriseRbacMatrixCard extends StatefulWidget {
  final String businessId;
  final String bossName;

  const EnterpriseRbacMatrixCard({
    super.key,
    required this.businessId,
    required this.bossName,
  });

  @override
  State<EnterpriseRbacMatrixCard> createState() =>
      _EnterpriseRbacMatrixCardState();
}

class _EnterpriseRbacMatrixCardState extends State<EnterpriseRbacMatrixCard> {
  EnterpriseRole _selectedRole = EnterpriseRole.accountingManager;
  String? _statusMsg;

  @override
  Widget build(BuildContext context) {
    final grantedCount = EnterpriseRbacEngine.grantedPermissionsCount(
      widget.businessId,
      _selectedRole,
    );
    const totalPossible = 48; // 8 modules x 6 actions

    return Container(
      key: const Key('enterprise_rbac_matrix_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TmgColors.onBrand,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF0F294A).withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.admin_panel_settings_outlined,
                size: 20,
                color: Color(0xFF0F294A),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Enterprise RBAC & Granular Permission Matrix (12 Roles)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F294A),
                  ),
                ),
              ),
              Text(
                '$grantedCount/$totalPossible Grants',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: TmgColors.positive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children:
                [
                  EnterpriseRole.accountingManager,
                  EnterpriseRole.procurementManager,
                  EnterpriseRole.hrManager,
                  EnterpriseRole.complianceOfficer,
                  EnterpriseRole.branchManager,
                  EnterpriseRole.auditorReadOnly,
                  EnterpriseRole.workerCashier,
                ].map((role) {
                  final selected = role == _selectedRole;
                  return ChoiceChip(
                    key: ValueKey('rbac_role_chip_${role.code}'),
                    label: Text(
                      role.label,
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: selected,
                    onSelected: (bool _) =>
                        setState(() => _selectedRole = role),
                  );
                }).toList(),
          ),
          const SizedBox(height: 10),
          ...EnterpriseModule.values.map((mod) {
            return Container(
              key: ValueKey('rbac_module_row_${mod.name}'),
              margin: const EdgeInsets.only(bottom: 5),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mod.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F294A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: PermissionAction.values.map((act) {
                      final allowed = EnterpriseRbacEngine.canPerform(
                        businessId: widget.businessId,
                        role: _selectedRole,
                        module: mod,
                        action: act,
                      );
                      return InkWell(
                        key: ValueKey(
                          'rbac_perm_${_selectedRole.code}_${mod.name}_${act.name}',
                        ),
                        onTap: () async {
                          await EnterpriseRbacEngine.setCustomOverride(
                            businessId: widget.businessId,
                            role: _selectedRole,
                            module: mod,
                            action: act,
                            allowed: !allowed,
                            updatedBy: widget.bossName,
                          );
                          if (!mounted) return;
                          setState(() {
                            _statusMsg =
                                '${_selectedRole.label}: ${mod.label} [${act.label}] -> ${!allowed ? "ALLOWED" : "REVOKED"}.';
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: allowed
                                ? const Color(0xFF16A34A)
                                      .withValues(alpha: 0.14)
                                : const Color(0xFF94A3B8)
                                      .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: allowed
                                  ? const Color(0xFF16A34A)
                                        .withValues(alpha: 0.5)
                                  : const Color(0xFF94A3B8)
                                        .withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            '${allowed ? "ALLOW" : "DENY"} ${act.label}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: allowed
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }),
          if (_statusMsg != null) ...[
            const SizedBox(height: 6),
            Container(
              key: const Key('rbac_matrix_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: TmgColors.positive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F294A),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
