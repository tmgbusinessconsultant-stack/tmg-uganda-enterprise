import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_security_mfa_card.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/security/enterprise_security_mfa_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p114_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseSecurityMfaEngine.resetForTesting();
  });
  group('Phase 11.4 (v3.84.0): BusinessModel Normalization, Security MFA & Zero-Trust Tenant Isolation', () {
    test('1. BusinessModel exposes normalized businessName & legalBusinessName with bossName fallback', () {
      final explicit = BusinessModel(
        id: 'biz_doha_1',
        businessName: 'Al-Noor Hypermarket Doha',
        legalBusinessName: 'Al-Noor Trading W.L.L.',
        bossName: 'Tariq Al-Mansoor',
        phone: '+97455001122',
        businessType: BusinessType.retail,
        planName: 'Enterprise',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
      );
      expect(explicit.businessName, 'Al-Noor Hypermarket Doha');
      expect(explicit.legalBusinessName, 'Al-Noor Trading W.L.L.');
      expect(explicit.bossName, 'Tariq Al-Mansoor');
      final legacy = BusinessModel(
        id: 'biz_legacy_1',
        bossName: 'Kampala General Store',
        phone: '+256700112233',
        businessType: BusinessType.retail,
        planName: 'Pro',
        monthlyFeeUGX: 0,
        amountPaidUGX: 0,
        branches: const [],
      );
      expect(legacy.businessName, 'Kampala General Store');
    });
    test('2. Enforces strict Role-Tier separation (Platform ADMIN vs Tenant BOSS) & Cross-Tenant Isolation', () async {
      expect(
        EnterpriseSecurityMfaEngine.classifyRoleTier('ADMIN'),
        EnterpriseRoleTier.platformSuperAdmin,
      );
      expect(
        EnterpriseSecurityMfaEngine.classifyRoleTier('BOSS'),
        EnterpriseRoleTier.tenantExecutive,
      );
      expect(
        EnterpriseSecurityMfaEngine.classifyRoleTier('ACCOUNTING_MANAGER'),
        EnterpriseRoleTier.tenantExecutive,
      );
      expect(
        EnterpriseSecurityMfaEngine.classifyRoleTier('WORKER'),
        EnterpriseRoleTier.frontlineAndExternal,
      );
      // Platform Super Admin cannot mutate tenant GL/POS records
      expect(
        () => EnterpriseSecurityMfaEngine.assertTenantAccess(
          actorRole: 'ADMIN',
          actorBusinessId: 'PLATFORM',
          targetBusinessId: 'biz_tenant_a',
          actorName: 'SaaS Super Admin',
          isTenantLedgerMutation: true,
        ),
        throwsA(isA()),
      );
      // Tenant A Boss cannot access Tenant B data
      expect(
        () => EnterpriseSecurityMfaEngine.assertTenantAccess(
          actorRole: 'BOSS',
          actorBusinessId: 'biz_tenant_a',
          targetBusinessId: 'biz_tenant_b',
          actorName: 'Boss A',
        ),
        throwsA(isA()),
      );
    });
    test('3. Enrolls & verifies Executive MFA, registers trusted devices & locks brute-force attempts', () async {
      const bizId = 'biz_phase114_mfa';
      const userId = 'usr_boss_1';
      expect(EnterpriseSecurityMfaEngine.requiresMfa(bizId, 'BOSS'), isTrue);
      EnterpriseSecurityMfaEngine.enrollMfa(
        businessId: bizId,
        userId: userId,
        secretCode: '654321',
      );
      expect(
        EnterpriseSecurityMfaEngine.verifyMfa(
          businessId: bizId,
          userId: userId,
          candidateCode: '654321',
        ),
        isTrue,
      );
      expect(
        EnterpriseSecurityMfaEngine.verifyMfa(
          businessId: bizId,
          userId: userId,
          candidateCode: '000000',
        ),
        isFalse,
      );
      final dev = await EnterpriseSecurityMfaEngine.registerTrustedDevice(
        businessId: bizId,
        userId: userId,
        deviceLabel: 'Doha HQ MacBook',
        actorName: 'Director Tariq',
      );
      expect(dev.deviceId, startsWith('DEV-'));
      expect(EnterpriseSecurityMfaEngine.trustedDevicesFor(bizId).length, 1);
      for (int i = 0; i < 5; i++) {
        await EnterpriseSecurityMfaEngine.recordFailedLogin(
          businessId: bizId,
          userId: userId,
        );
      }
      expect(
        EnterpriseSecurityMfaEngine.isAccountLocked(bizId, userId),
        isTrue,
      );
    });
    testWidgets(
      '4. EnterpriseSecurityMfaCard renders MFA enrollment & trusted device registration',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseSecurityMfaCard(
                  businessId: 'biz_phase114_ui',
                  bossName: 'Boss Tariq',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('enterprise_security_mfa_card')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('enroll_exec_mfa_btn')));
        await tester.pump();
        expect(find.text('MFA ENROLLED'), findsOneWidget);
      },
    );
  });
}
