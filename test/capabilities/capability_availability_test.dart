import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/capability_availability_resolver.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';

void main() {
  group('CapabilityAvailabilityResolver Policy & Isolation', () {
    final verifiedBoss = TmgUserContext.verified(
      userId: 'usr_boss_cap',
      userName: 'Director Amina',
      roleCode: 'BOSS',
      businessId: 'biz_cap_01',
    );
    final verifiedWorker = TmgUserContext.verified(
      userId: 'usr_worker_cap',
      userName: 'Cashier Bob',
      roleCode: 'WORKER',
      businessId: 'biz_cap_01',
    );
    final unverifiedActor = TmgUserContext(
      userId: 'forged',
      userName: 'Forged',
      roleCode: 'BOSS',
      businessId: 'biz_cap_01',
    );

    test(
      '1. Denies industry-specific capabilities outside matching sector',
      () {
        final pharmacyCap = TmgCapabilityRegistry.byId(
          'operations.industry.pharmacy',
        )!;
        final retailResult = CapabilityAvailabilityResolver.evaluate(
          capability: pharmacyCap,
          industry: BusinessType.retail,
          actor: verifiedBoss,
        );
        expect(retailResult.available, isFalse);
        expect(
          retailResult.reason,
          CapabilityAvailabilityReason.notSupportedForIndustry,
        );

        final pharmacyResult = CapabilityAvailabilityResolver.evaluate(
          capability: pharmacyCap,
          industry: BusinessType.pharmacy,
          actor: verifiedBoss,
        );
        expect(pharmacyResult.available, isTrue);
      },
    );

    test('2. Denies unverified actors and enforces role write permissions', () {
      final assetsCap = TmgCapabilityRegistry.byId(
        'operations.assets.registry',
      )!;
      final forgedRes = CapabilityAvailabilityResolver.evaluate(
        capability: assetsCap,
        industry: BusinessType.retail,
        actor: unverifiedActor,
      );
      expect(forgedRes.available, isFalse);
      expect(forgedRes.reason, CapabilityAvailabilityReason.permissionDenied);

      final workerRes = CapabilityAvailabilityResolver.evaluate(
        capability: assetsCap,
        industry: BusinessType.retail,
        actor: verifiedWorker,
      );
      expect(workerRes.available, isFalse);
      expect(workerRes.reason, CapabilityAvailabilityReason.permissionDenied);
    });

    test(
      '3. Enforces offline availability & strict verification status gates',
      () {
        final aiCap = TmgCapabilityRegistry.byId(
          'inspector_ai.copilot.diagnostics',
        )!;
        final offlineRes = CapabilityAvailabilityResolver.evaluate(
          capability: aiCap,
          industry: BusinessType.retail,
          actor: verifiedBoss,
          isOnline: false,
        );
        expect(offlineRes.available, isFalse);
        expect(
          offlineRes.reason,
          CapabilityAvailabilityReason.unavailableOffline,
        );

        final unverifiedInStrictMode = CapabilityAvailabilityResolver.evaluate(
          capability: aiCap,
          industry: BusinessType.retail,
          actor: verifiedBoss,
          isOnline: true,
          requireVerifiedImplementation: true,
        );
        expect(unverifiedInStrictMode.available, isFalse);
        expect(
          unverifiedInStrictMode.reason,
          CapabilityAvailabilityReason.implementationNotVerified,
        );
      },
    );
  });
}
