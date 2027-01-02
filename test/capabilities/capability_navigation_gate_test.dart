import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/capability_access_coordinator.dart';
import 'package:tmg_app/core/capabilities/capability_entitlement_adapter.dart';
import 'package:tmg_app/core/capabilities/capability_navigation_gate.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('Stage 05F-1G3I & G3J: Navigation Gate & Certification', () {
    TmgStore createStore({
      String role = 'BOSS',
      BusinessType sector = BusinessType.retail,
    }) {
      final store = TmgStore();
      final biz = BusinessModel(
        id: 'biz_nav_cert',
        businessName: 'Doha Global Enterprise',
        bossName: 'Director Amina',
        phone: '+97444009988',
        businessType: sector,
        planName: 'Enterprise',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
        currencyCode: 'QAR',
        isDemo: false,
        lifecycleState: WorkspaceLifecycleState.active,
      );
      store.businesses
        ..clear()
        ..add(biz);
      store.currentUserRole = role;
      store.loggedInUserName = 'Director Amina';
      return store;
    }

    test(
      '1. Unknown route fails closed without falling back to Operations',
      () async {
        final store = createStore();
        final decision = await CapabilityNavigationGate.evaluateRoute(
          store,
          routeKey: 'unregistered_rogue_route',
        );

        expect(decision.allowed, isFalse);
        expect(decision.explanation, contains('Unregistered route'));
      },
    );

    test('2. Authorized route resolves exact BOS pillar and permits workspace entry', () async {
      final store = createStore(role: 'BOSS');
      final decision = await CapabilityNavigationGate.evaluateRoute(
        store,
        routeKey: 'document_vault',
        accessMode: CapabilityAccessMode.mixed,
        action: CapabilityEntitlementAction.openWorkspace,
        isOnline: false,
      );

      expect(decision.allowed, isTrue);
      expect(decision.pillar, BosModule.documents);
    });

    test('3. Cross-sector route (pharmacy_rx for retail) is denied at navigation gate', () async {
      final store = createStore(role: 'BOSS', sector: BusinessType.retail);
      final decision = await CapabilityNavigationGate.evaluateRoute(
        store,
        routeKey: 'pharmacy_rx',
        isOnline: false,
      );

      expect(decision.allowed, isFalse);
      expect(decision.pillar, BosModule.operations);
      expect(
        decision.capabilityResult?.reason,
        CapabilityAccessReason.industryDenied,
      );
    });
  });
}
