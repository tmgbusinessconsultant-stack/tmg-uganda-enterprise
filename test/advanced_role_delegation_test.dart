import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/features/enterprise/role_delegation_screen.dart';
import 'package:tmg_app/services/governance/role_delegation_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/persistence/enterprise_persistence_service.dart';

void main() {
  group(
    'v3.37 Advanced Role Delegation, RBAC Limits & Dual Approval Engine',
    () {
      setUpAll(() async {
        final dir = Directory.systemTemp.createTempSync('tmg_v337_rbac_');
        Hive.init(dir.path);
        await EnterprisePersistenceService.initializeAndHydrate();
      });
      setUp(() async {
        await EnterprisePersistenceService.clearAllBoxesForTest();
        RoleDelegationEngine.clearForTest();
      });
      test('1. Enforces approval limits, time-bound acting delegation, expiry & dual-approval threshold', () async {
        expect(
          BosGovernanceGuard.pillarForRoute('advanced_role_delegation'),
          equals(BosModule.staff),
        );
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        final initialCheck = RoleDelegationEngine.evaluateAuthority(
          store: store,
          actorName: 'Sarah Supervisor',
          baseTier: EnterpriseAuthorityTier.supervisor,
          requiredPermission: EnterprisePermission.procurementApprovePo,
          amount: 6000000,
        );
        expect(initialCheck.authorized, isFalse);
        final now = DateTime.now();
        final grant = await RoleDelegationEngine.createDelegation(
          store: store,
          delegatorName: 'Kato Musa (CEO)',
          delegatorTier: EnterpriseAuthorityTier.ceo,
          delegateeName: 'Sarah Supervisor',
          grantedTier: EnterpriseAuthorityTier.director,
          reason: 'CEO Annual Leave Coverage',
          validFrom: now.subtract(const Duration(minutes: 5)),
          validTo: now.add(const Duration(days: 7)),
        );
        expect(grant.isActiveAt(now), isTrue);
        final delegatedCheck = RoleDelegationEngine.evaluateAuthority(
          store: store,
          actorName: 'Sarah Supervisor',
          baseTier: EnterpriseAuthorityTier.supervisor,
          requiredPermission: EnterprisePermission.procurementApprovePo,
          amount: 60000000,
          atTime: now,
        );
        expect(delegatedCheck.authorized, isTrue);
        expect(delegatedCheck.requiresDualApproval, isTrue);
        expect(delegatedCheck.delegatorSource, equals('Kato Musa (CEO)'));
        final expiredCheck = RoleDelegationEngine.evaluateAuthority(
          store: store,
          actorName: 'Sarah Supervisor',
          baseTier: EnterpriseAuthorityTier.supervisor,
          requiredPermission: EnterprisePermission.procurementApprovePo,
          amount: 6000000,
          atTime: now.add(const Duration(days: 8)),
        );
        expect(expiredCheck.authorized, isFalse);
      });
      testWidgets(
        '2. RoleDelegationScreen renders tier policy, delegation form & audit registry',
        (tester) async {
          final store = TmgStore();
          store.enterDemoWorkspace(role: 'BOSS');
          await tester.pumpWidget(
            MaterialApp(home: RoleDelegationScreen(store: store)),
          );
          await tester.pumpAndSettle();
          expect(find.text('Advanced Role Delegation & RBAC'), findsOneWidget);
          expect(
            find.text('GRANT TIME-BOUND ACTING AUTHORITY'),
            findsOneWidget,
          );
          expect(find.text('Activate Delegation Grant'), findsOneWidget);
        },
      );
    },
  );
}
