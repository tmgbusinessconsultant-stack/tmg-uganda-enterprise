import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/capability_access_coordinator.dart';
import 'package:tmg_app/core/capabilities/capability_entitlement_adapter.dart';
import 'package:tmg_app/core/capabilities/capability_trusted_evidence_provider.dart';
import 'package:tmg_app/core/capabilities/tmg_capability_registry.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('Stage 05F-1G3H: CapabilityTrustedEvidenceProvider', () {
    final docsVault = TmgCapabilityRegistry.byId('documents.vault.governance')!;

    TmgStore createProductionStore({
      String role = 'BOSS',
      WorkspaceLifecycleState lifecycle = WorkspaceLifecycleState.active,
    }) {
      final store = TmgStore();
      final prodBiz = BusinessModel(
        id: 'biz_prod_g3h',
        businessName: 'Al-Noor Trading Co',
        bossName: 'Director Amina',
        phone: '+97444001122',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
        currencyCode: 'QAR',
        isDemo: false,
        lifecycleState: lifecycle,
      );
      store.businesses
        ..clear()
        ..add(prodBiz);
      store.currentUserRole = role;
      store.loggedInUserName = 'Director Amina';
      return store;
    }

    test('1. Demo workspace is flagged isDemoWorkspace and denied production capability entry', () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');

      final ctx = await CapabilityTrustedEvidenceProvider.resolveFromStore(
        store,
        isOnline: false,
      );

      expect(ctx.actorEvidence.isDemoWorkspace, isTrue);

      final result = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: ctx.businessId,
        industry: ctx.industry,
        actor: ctx.actor,
        actorEvidence: ctx.actorEvidence,
        workspaceEntitlement: ctx.workspaceEntitlement,
        accessMode: CapabilityAccessMode.readOnly,
        action: CapabilityEntitlementAction.openWorkspace,
        isOnline: ctx.isOnline,
      );

      expect(result.allowed, isFalse);
      expect(result.reason, CapabilityAccessReason.actorUnverified);
    });

    test('2. Unauthenticated store session fails closed', () async {
      final store = createProductionStore(role: '');

      final ctx = await CapabilityTrustedEvidenceProvider.resolveFromStore(
        store,
        isOnline: false,
      );

      expect(ctx.actorEvidence.localSessionAuthenticated, isFalse);
      expect(ctx.actor.hasVerifiedIdentity, isFalse);

      final result = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: ctx.businessId,
        industry: ctx.industry,
        actor: ctx.actor,
        actorEvidence: ctx.actorEvidence,
        workspaceEntitlement: ctx.workspaceEntitlement,
        accessMode: CapabilityAccessMode.readOnly,
        action: CapabilityEntitlementAction.openWorkspace,
        isOnline: ctx.isOnline,
      );

      expect(result.allowed, isFalse);
      expect(result.reason, CapabilityAccessReason.actorUnverified);
    });

    test('3. Authenticated non-demo offline store session receives restricted offline trust', () async {
      final store = createProductionStore(role: 'BOSS');

      final ctx = await CapabilityTrustedEvidenceProvider.resolveFromStore(
        store,
        isOnline: false,
      );

      expect(ctx.actorEvidence.isDemoWorkspace, isFalse);
      expect(ctx.actorEvidence.localSessionAuthenticated, isTrue);
      expect(ctx.actor.hasVerifiedIdentity, isTrue);

      final openRes = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: ctx.businessId,
        industry: ctx.industry,
        actor: ctx.actor,
        actorEvidence: ctx.actorEvidence,
        workspaceEntitlement: ctx.workspaceEntitlement,
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.openWorkspace,
        isOnline: false,
      );
      expect(openRes.allowed, isTrue);

      final mutateRes = CapabilityAccessCoordinator.evaluate(
        capability: docsVault,
        businessId: ctx.businessId,
        industry: ctx.industry,
        actor: ctx.actor,
        actorEvidence: ctx.actorEvidence,
        workspaceEntitlement: ctx.workspaceEntitlement,
        accessMode: CapabilityAccessMode.transactional,
        action: CapabilityEntitlementAction.executeMutation,
        isOnline: false,
      );
      expect(mutateRes.allowed, isFalse);
      expect(
        mutateRes.reason,
        CapabilityAccessReason.offlineActorMutationDenied,
      );
    });

    test(
      '4. Suspended workspace is marked sessionRevoked and denied entry',
      () async {
        final store = createProductionStore(
          role: 'BOSS',
          lifecycle: WorkspaceLifecycleState.suspended,
        );

        final ctx = await CapabilityTrustedEvidenceProvider.resolveFromStore(
          store,
          isOnline: false,
        );

        expect(ctx.actorEvidence.sessionRevoked, isTrue);

        final result = CapabilityAccessCoordinator.evaluate(
          capability: docsVault,
          businessId: ctx.businessId,
          industry: ctx.industry,
          actor: ctx.actor,
          actorEvidence: ctx.actorEvidence,
          workspaceEntitlement: ctx.workspaceEntitlement,
          accessMode: CapabilityAccessMode.readOnly,
          action: CapabilityEntitlementAction.openWorkspace,
          isOnline: false,
        );

        expect(result.allowed, isFalse);
        expect(result.reason, CapabilityAccessReason.actorUnverified);
      },
    );
  });
}
