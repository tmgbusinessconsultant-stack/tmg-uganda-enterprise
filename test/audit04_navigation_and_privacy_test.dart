import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/bos_architecture.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/features/sectors/industry_modules_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  group('Audit 04 Step 4: Navigation Diagnostics, Custom Sector Gating & Patient Privacy', () {
    test('1. Records diagnostic warning on unregistered routes without breaking fallback', () {
      BosGovernanceGuard.unregisteredRouteDiagnostics.clear();
      expect(
        BosGovernanceGuard.isRouteRegistered('unknown_xyz_route'),
        isFalse,
      );
      expect(BosGovernanceGuard.tryPillarForRoute('unknown_xyz_route'), isNull);
      expect(
        BosGovernanceGuard.unregisteredRouteDiagnostics,
        contains('unknown_xyz_route'),
      );
      expect(
        BosGovernanceGuard.pillarForRoute('unknown_xyz_route'),
        BosModule.operations,
      );
    });

    test('2. Custom sector restricts modules when explicit business configuration is supplied', () {
      final restricted = BosGovernanceGuard.allowedModulesForSector(
        BusinessType.custom,
        configuredCustomModules: {'retail', 'pos'},
      );
      expect(restricted, {'retail', 'pos'});
      expect(
        BosGovernanceGuard.isModuleAllowed(
          BusinessType.custom,
          'pharmacy',
          configuredCustomModules: {'retail', 'pos'},
        ),
        isFalse,
      );
    });

    testWidgets(
      '3. Pharmacy WhatsApp notification requires explicit patient consent dialog',
      (tester) async {
        final store = TmgStore();
        final pharmBiz = BusinessModel(
          id: 'biz_pharm_priv',
          businessName: 'Doha Clinical Pharmacy',
          bossName: 'Director Amina',
          phone: '+97444001122',
          businessType: BusinessType.pharmacy,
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
          ..add(pharmBiz);
        store.activeBusinessId = 'biz_pharm_priv';
        store.currentUserRole = 'BOSS';
        store.loggedInUserName = 'Director Amina';

        store.allPrescriptions.add(
          PharmacyPrescriptionModel(
            id: 'rx_priv_01',
            businessId: store.activeBusinessId,
            patientName: 'Sara Al-Mansoor',
            patientPhone: '+97455112233',
            medicinesSummary: 'Controlled Analgesic',
            totalFeeUGX: 50,
            currencyCode: 'QAR',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(home: IndustryModulesScreen(store: store)),
        );
        await tester.pumpAndSettle();

        final waButton = find.byIcon(Icons.chat).first;
        await tester.ensureVisible(waButton);
        await tester.tap(waButton);
        await tester.pumpAndSettle();

        expect(find.text('Patient Privacy & Consent Check'), findsOneWidget);
        expect(find.text('Confirm Consent & Send'), findsOneWidget);
      },
    );
  });
}
