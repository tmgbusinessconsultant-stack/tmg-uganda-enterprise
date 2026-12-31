import 'package:hive/hive.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:tmg_app/core/capabilities/capability_permission_policy.dart';
import 'package:tmg_app/core/capabilities/capability_rbac_adapter.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  late Directory hiveTestDirectory;

  setUpAll(() async {
    hiveTestDirectory = await Directory.systemTemp.createTemp(
      'tmg_capability_rbac_',
    );

    Hive.init(hiveTestDirectory.path);
  });

  tearDownAll(() async {
    await Hive.close();

    if (hiveTestDirectory.existsSync()) {
      hiveTestDirectory.deleteSync(recursive: true);
    }
  });

  group('Stage 05F-1D: Conservative RBAC Adapter', () {
    const businessId = 'biz_cap_rbac_test';

    late TmgUserContext boss;
    late TmgUserContext worker;

    setUp(() {
      EnterpriseRbacEngine.resetForTesting();

      boss = TmgUserContext.verified(
        userId: 'boss_cap_test',
        userName: 'Verified Boss',
        roleCode: 'BOSS',
        businessId: businessId,
      );

      worker = TmgUserContext.verified(
        userId: 'worker_cap_test',
        userName: 'Verified Worker',
        roleCode: 'WORKER',
        businessId: businessId,
      );
    });

    test('1. Verified boss receives explicitly mapped sales permission', () {
      final result = CapabilityRbacAdapter.evaluate(
        permission: CapabilityPermission.salesWrite,
        actor: boss,
        businessId: businessId,
      );

      expect(result.allowed, isTrue);
    });

    test('2. Worker cannot access restricted finance operations', () {
      final result = CapabilityRbacAdapter.evaluate(
        permission: CapabilityPermission.financeRead,
        actor: worker,
        businessId: businessId,
      );

      expect(result.allowed, isFalse);
    });

    test('3. Unknown enterprise roles are rejected', () {
      final unknown = TmgUserContext.verified(
        userId: 'unknown_actor',
        userName: 'Unknown Actor',
        roleCode: 'UNKNOWN_ROLE',
        businessId: businessId,
      );

      final result = CapabilityRbacAdapter.evaluate(
        permission: CapabilityPermission.salesRead,
        actor: unknown,
        businessId: businessId,
      );

      expect(result.allowed, isFalse);
    });

    test('4. Unverified actors are rejected', () {
      final unverified = TmgUserContext(
        userId: 'unverified',
        userName: 'Unverified',
        roleCode: 'BOSS',
        businessId: businessId,
      );

      final result = CapabilityRbacAdapter.evaluate(
        permission: CapabilityPermission.salesRead,
        actor: unverified,
        businessId: businessId,
      );

      expect(result.allowed, isFalse);
    });

    test('5. Cross-business access is rejected', () {
      final result = CapabilityRbacAdapter.evaluate(
        permission: CapabilityPermission.salesRead,
        actor: boss,
        businessId: 'another_business',
      );

      expect(result.allowed, isFalse);
    });

    test('6. Unsupported industry permissions fail closed', () {
      final result = CapabilityRbacAdapter.evaluate(
        permission: CapabilityPermission.waterBilling,
        actor: boss,
        businessId: businessId,
      );

      expect(result.decision, CapabilityPermissionDecision.unsupported);
    });

    test('7. Explicit RBAC denial overrides default boss access', () async {
      await EnterpriseRbacEngine.setCustomOverride(
        businessId: businessId,
        role: EnterpriseRole.bossOwner,
        module: EnterpriseModule.posCommerce,
        action: PermissionAction.create,
        allowed: false,
        updatedBy: 'Security Test',
      );

      final result = CapabilityRbacAdapter.evaluate(
        permission: CapabilityPermission.salesWrite,
        actor: boss,
        businessId: businessId,
      );

      expect(result.allowed, isFalse);
    });

    test('8. Every required permission must be authorized', () {
      final result = CapabilityRbacAdapter.evaluateAll(
        requiredPermissions: {'sales.read', 'water.billing'},
        actor: boss,
        businessId: businessId,
      );

      expect(result.allowed, isFalse);
    });

    test('9. Unknown permission identifiers fail closed', () {
      final result = CapabilityRbacAdapter.evaluateAll(
        requiredPermissions: {'admin.everything'},
        actor: boss,
        businessId: businessId,
      );

      expect(result.allowed, isFalse);
    });

    test('10. Empty permission requirements do not grant access', () {
      final result = CapabilityRbacAdapter.evaluateAll(
        requiredPermissions: {},
        actor: boss,
        businessId: businessId,
      );

      expect(result.allowed, isFalse);
    });
  });
}
