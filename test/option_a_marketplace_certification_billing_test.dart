import 'package:tmg_app/models/developer/developer_identity_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/enterprise/developer_portal_screen.dart';
import 'package:tmg_app/services/enterprise/enterprise_p2_engine.dart';

import 'helpers/test_app_harness.dart';

void main() {
  group('Option A: Marketplace Developer Verification, Certification & Billing Governance', () {
    test('1. Security Certification Levels progress from Bronze to Certified Secure', () {
      final dev = EnterpriseP2Engine.registerDeveloper(
        companyName: 'Nile Cloud Tax Systems',
        taxId: 'TIN-992011',
        country: 'Uganda',
        payoutAccount: 'Stanbic Corporate 01009988',
      );
      final app = EnterpriseP2Engine.submitAppForReview(
        developerId: dev.developerId,
        developerName: dev.companyName,
        name: 'EFRIS Automated Tax Bridge',
        description: 'Real-time tax invoice signing and compliance connector.',
        category: 'Tax',
        monthlyPriceUsd: 49.0,
        requestedPermissions: const [
          'read:invoices',
          'accounting:write',
          'webhooks:manage',
        ],
      );

      expect(app.certificationTier, AppCertificationTier.uncertified);

      final bronze = EnterpriseP2Engine.certifyMarketplaceApp(
        appId: app.appId,
        owaspValidated: true,
        vulnerabilityScanPassed: false,
        dpaSigned: false,
      );
      expect(bronze.tier, AppCertificationTier.bronze);

      final silver = EnterpriseP2Engine.certifyMarketplaceApp(
        appId: app.appId,
        owaspValidated: true,
        vulnerabilityScanPassed: true,
        dpaSigned: false,
      );
      expect(silver.tier, AppCertificationTier.silver);

      final gold = EnterpriseP2Engine.certifyMarketplaceApp(
        appId: app.appId,
        owaspValidated: true,
        vulnerabilityScanPassed: true,
        dpaSigned: true,
      );
      expect(gold.tier, AppCertificationTier.gold);

      final certifiedSecure = EnterpriseP2Engine.certifyMarketplaceApp(
        appId: app.appId,
        owaspValidated: true,
        vulnerabilityScanPassed: true,
        dpaSigned: true,
        penTestReportRef: 'PENTEST-2026-Q4-PASS',
      );
      expect(certifiedSecure.tier, AppCertificationTier.certifiedSecure);
      expect(certifiedSecure.penTestReportRef, 'PENTEST-2026-Q4-PASS');

      final updatedApp = EnterpriseP2Engine.allMarketplaceApps.firstWhere(
        (a) => a.appId == app.appId,
      );
      expect(
        updatedApp.certificationTier,
        AppCertificationTier.certifiedSecure,
      );
    });

    test('2. Permission Risk Scoring classifies Low, Medium & High scopes accurately', () {
      final lowRisk = EnterpriseP2Engine.evaluatePermissionRisk(const [
        'read:catalog',
        'read:branches',
      ]);
      expect(lowRisk.level, PermissionRiskLevel.low);
      expect(lowRisk.highRiskScopes, isEmpty);

      final medRisk = EnterpriseP2Engine.evaluatePermissionRisk(const [
        'read:invoices',
        'webhooks:manage',
      ]);
      expect(medRisk.level, PermissionRiskLevel.medium);
      expect(medRisk.mediumRiskScopes, contains('webhooks:manage'));

      final highRisk = EnterpriseP2Engine.evaluatePermissionRisk(const [
        'payments:refund',
        'accounting:write',
      ]);
      expect(highRisk.level, PermissionRiskLevel.high);
      expect(
        highRisk.highRiskScopes,
        containsAll(['payments:refund', 'accounting:write']),
      );
    });

    test('3. Enterprise App Install Approval enforces admin sign-off and executes 80/20 billing + tax statement', () {
      final dev = EnterpriseP2Engine.registerDeveloper(
        companyName: 'Gulf Treasury Connectors',
        taxId: 'CR-774120',
        country: 'Qatar',
        payoutAccount: 'QNB IBAN QA58QNBA000000000000123456',
      );
      EnterpriseP2Engine.updateDeveloperKycCheck(
        developerId: dev.developerId,
        pillar: 'identityVerified',
        verified: true,
      );
      EnterpriseP2Engine.updateDeveloperKycCheck(
        developerId: dev.developerId,
        pillar: 'businessVerified',
        verified: true,
      );
      EnterpriseP2Engine.updateDeveloperKycCheck(
        developerId: dev.developerId,
        pillar: 'taxVerified',
        verified: true,
      );
      EnterpriseP2Engine.updateDeveloperKycCheck(
        developerId: dev.developerId,
        pillar: 'bankVerified',
        verified: true,
      );
      expect(
        EnterpriseP2Engine.isDeveloperFullyVerified(dev.developerId),
        isTrue,
      );

      final app = EnterpriseP2Engine.submitAppForReview(
        developerId: dev.developerId,
        developerName: dev.companyName,
        name: 'Enterprise Bank Auto-Reconciler',
        description: 'Automated ISO-20022 treasury sync.',
        category: 'Payments',
        monthlyPriceUsd: 100.0,
        requestedPermissions: const ['payments:initiate', 'accounting:write'],
      );
      EnterpriseP2Engine.reviewMarketplaceApp(appId: app.appId, approve: true);
      EnterpriseP2Engine.certifyMarketplaceApp(
        appId: app.appId,
        owaspValidated: true,
        vulnerabilityScanPassed: true,
        dpaSigned: true,
        penTestReportRef: 'ISO27001-PEN-2026',
      );

      expect(
        () => EnterpriseP2Engine.installMarketplaceApp(
          businessId: 'biz_ent_900',
          appId: app.appId,
          actorName: 'Analyst Sara',
          requireEnterpriseApproval: true,
        ),
        throwsStateError,
      );

      final req = EnterpriseP2Engine.requestAppInstall(
        businessId: 'biz_ent_900',
        appId: app.appId,
        requestedBy: 'Analyst Sara',
      );
      expect(req.status, 'PENDING_APPROVAL');
      expect(req.riskAssessment.level, PermissionRiskLevel.high);

      final approvedReq = EnterpriseP2Engine.decideAppInstallRequest(
        requestId: req.requestId,
        approve: true,
        decidedBy: 'CFO Tariq',
        decisionNotes: 'Approved after Certified Secure verification.',
      );
      expect(approvedReq.status, 'APPROVED');

      final installed = EnterpriseP2Engine.installedAppsForBusiness(
        'biz_ent_900',
      );
      expect(installed.any((i) => i.appId == app.appId), isTrue);

      final stmt = EnterpriseP2Engine.developerFinancialStatement(
        dev.developerId,
      );
      expect(stmt['grossRevenueUsd'], 100.0);
      expect(stmt['developerGrossShareUsd'], 80.0);
      expect(stmt['tmgCommissionUsd'], 20.0);
      expect(stmt['pendingTaxUsd'], 8.0);
      expect(stmt['pendingNetUsd'], 72.0);
    });

    testWidgets(
      '4. DeveloperPortalScreen renders Certification Tier & Permission Risk badges',
      (tester) async {
        final dev = EnterpriseP2Engine.registerDeveloper(
          companyName: 'Doha Logistics Tech',
          taxId: 'CR-991002',
          country: 'Qatar',
          payoutAccount: 'QNB-8821',
        );
        final app = EnterpriseP2Engine.submitAppForReview(
          developerId: dev.developerId,
          developerName: dev.companyName,
          name: 'Fleet Customs Clearance Sync',
          description: 'Automated customs manifest validation.',
          category: 'Logistics',
          monthlyPriceUsd: 35.0,
          requestedPermissions: const ['read:orders', 'webhooks:manage'],
        );
        EnterpriseP2Engine.certifyMarketplaceApp(
          appId: app.appId,
          owaspValidated: true,
          vulnerabilityScanPassed: true,
          dpaSigned: true,
        );

        await tester.pumpWidget(
          wrapTestableWidget(
            Scaffold(
              body: DeveloperPortalScreen(
                developerId: dev.developerId,
                session: DeveloperIdentity(
                  developerId: dev.developerId,
                  firebaseUid: 'uid_dev_01',
                  organizationId: 'org_01',
                  ownerUserId: 'uid_dev_01',
                  companyName: dev.companyName,
                  email: 'dev@tmg.test',
                  emailVerified: true,
                  mfaEnabled: true,
                  status: 'APPROVED',
                  registeredAtUtc: DateTime.utc(2026, 1, 1),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.textContaining('Tier: GOLD'), findsOneWidget);
        expect(find.textContaining('Risk: MEDIUM'), findsOneWidget);
      },
    );
  });
}
