import 'tmg_capability_registry.dart';

enum CapabilityPermission {
  agricultureFarm('agriculture.farm'),
  analyticsRead('analytics.read'),
  assetsManage('assets.manage'),
  auditRead('audit.read'),
  crmWrite('crm.write'),
  documentsRead('documents.read'),
  financeRead('finance.read'),
  fuelShifts('fuel.shifts'),
  governanceRead('governance.read'),
  logisticsFleet('logistics.fleet'),
  operationsRead('operations.read'),
  pharmacyDispense('pharmacy.dispense'),
  procurementManage('procurement.manage'),
  rentalsManage('rentals.manage'),
  restaurantOrders('restaurant.orders'),
  saccoLedger('sacco.ledger'),
  salesRead('sales.read'),
  salesWrite('sales.write'),
  schoolFees('school.fees'),
  serviceJobs('service.jobs'),
  waterBilling('water.billing'),
  workforceManage('workforce.manage');

  final String code;
  const CapabilityPermission(this.code);

  static CapabilityPermission? fromCode(String raw) {
    final normalized = raw.trim().toLowerCase();

    for (final permission in values) {
      if (permission.code == normalized) {
        return permission;
      }
    }

    return null;
  }
}

enum CapabilityPermissionDecision { allowed, denied, unsupported }

class CapabilityPermissionResult {
  final CapabilityPermissionDecision decision;
  final String explanation;

  const CapabilityPermissionResult({
    required this.decision,
    required this.explanation,
  });

  bool get allowed => decision == CapabilityPermissionDecision.allowed;
}

/// Typed capability permission vocabulary.
///
/// This initial policy deliberately does not infer authorization
/// from role names or broad module permissions.
///
/// A future integration must supply trusted authorization decisions.
abstract final class CapabilityPermissionPolicy {
  static CapabilityPermissionResult validateVocabulary(
    TmgCapabilityDefinition capability,
  ) {
    for (final code in capability.requiredPermissions) {
      if (CapabilityPermission.fromCode(code) == null) {
        return CapabilityPermissionResult(
          decision: CapabilityPermissionDecision.unsupported,
          explanation: 'Unsupported capability permission: $code.',
        );
      }
    }

    return const CapabilityPermissionResult(
      decision: CapabilityPermissionDecision.denied,
      explanation:
          'Permission vocabulary recognized. '
          'Authoritative authorization is not yet connected.',
    );
  }
}
