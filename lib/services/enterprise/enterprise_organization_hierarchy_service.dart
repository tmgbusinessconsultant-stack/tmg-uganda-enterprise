import '../../models/business_model.dart';
import '../compliance/enterprise_retention_legal_hold_engine.dart';
import '../security/enterprise_rbac_engine.dart';

class EnterpriseOrganizationHierarchyService {
  static List<BusinessModel> subsidiariesOf(
    String parentBusinessId,
    List<BusinessModel> allBusinesses,
  ) {
    final parentId = parentBusinessId.trim();
    if (parentId.isEmpty) return const [];
    return allBusinesses
        .where(
          (b) =>
              (b.parentBusinessId ?? '').trim() == parentId && b.id != parentId,
        )
        .toList();
  }

  static Set<String> consolidatedGroupIds(
    String rootBusinessId,
    List<BusinessModel> allBusinesses,
  ) {
    final root = rootBusinessId.trim();
    if (root.isEmpty) return const {};
    final ids = <String>{root};
    bool added = true;
    while (added) {
      added = false;
      for (final b in allBusinesses) {
        final parent = (b.parentBusinessId ?? '').trim();
        if (parent.isNotEmpty && ids.contains(parent) && ids.add(b.id)) {
          added = true;
        }
      }
    }
    return ids;
  }

  static void assertWriteAllowed({
    required String roleCode,
    required EnterpriseModule module,
    PermissionAction action = PermissionAction.create,
  }) {
    final role = EnterpriseRole.fromCode(roleCode);
    if (role == EnterpriseRole.auditorReadOnly ||
        role == EnterpriseRole.externalPartner) {
      throw RbacAccessDeniedException(
        '${role.label} is strictly read-only and cannot perform ${action.label} in ${module.label}.',
      );
    }
  }

  static void assertTenantDeletionAllowed(String businessId) {
    final holds = EnterpriseRetentionLegalHoldEngine.activeHoldsForBusiness(
      businessId,
    );
    if (holds.isNotEmpty) {
      throw RetentionComplianceException(
        'LEGAL HOLD BLOCK: Tenant $businessId cannot be deleted while hold "${holds.first.caseReference}" is active.',
      );
    }
  }
}
