import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_blueprint_editions_card.dart';
import 'package:tmg_app/services/platform_core/enterprise_architecture_core.dart';
import 'package:tmg_app/services/platform_core/enterprise_blueprint_and_editions.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_v410_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseEditionCatalog.resetForTesting();
    EnterpriseMetadataRegistry.resetForTesting();
  });
  group(
    'v4.1.0: Industry Blueprints, Role-Home Workspaces & SaaS Editions',
    () {
      test('1. Codifies 10 Permanent Architecture Rules & provisions 8 Industry Blueprints without sector-specific code', () async {
        expect(EnterpriseArchitectureConstitution.tenPermanentRules.length, 10);
        expect(IndustryBlueprintRegistry.blueprints.length, 12);
        const bizId = 'biz_v41_pharma';
        final docsCreated =
            await IndustryBlueprintRegistry.applyBlueprintToBusiness(
              businessId: bizId,
              industryCode: 'PHARMACY_HEALTHCARE',
              bossName: 'Director Tariq',
            );
        expect(docsCreated, 2);
        expect(
          EnterpriseMetadataRegistry.valuesFor(bizId, 'ASSET_TYPES'),
          contains('Vaccine Chillers'),
        );
        expect(
          EnterpriseDocumentCenterService.documentsForBusiness(bizId)
              .where((d) => d.title.startsWith('Pharmacy & Healthcare:'))
              .length,
          2,
        );
      });
      test('2. Enforces SaaS Edition capability activation (Starter -> Government) & Role-Home Workspaces', () {
        const bizId = 'biz_v41_editions';
        EnterpriseEditionCatalog.setEditionForBusiness(
          bizId,
          EnterpriseEditionTier.starter,
        );
        expect(
          EnterpriseEditionCatalog.isCapabilityEnabled(
            bizId,
            EnterpriseCapability.accounting,
          ),
          isFalse,
        );
        expect(
          EnterpriseEditionCatalog.isCapabilityEnabled(
            bizId,
            EnterpriseCapability.securityUsers,
          ),
          isTrue,
        );
        EnterpriseEditionCatalog.setEditionForBusiness(
          bizId,
          EnterpriseEditionTier.government,
        );
        expect(
          EnterpriseEditionCatalog.isCapabilityEnabled(
            bizId,
            EnterpriseCapability.retentionLegalHold,
          ),
          isTrue,
        );
        expect(
          EnterpriseEditionCatalog.isCapabilityEnabled(
            bizId,
            EnterpriseCapability.disasterRecovery,
          ),
          isTrue,
        );
        final acctHome = RoleHomeWorkspaceRegistry.homeForRole(
          EnterpriseRole.accountingManager,
        );
        expect(acctHome.primaryKpis, contains('Trial Balance'));
        final auditorHome = RoleHomeWorkspaceRegistry.homeForRole(
          EnterpriseRole.auditorReadOnly,
        );
        expect(auditorHome.workspaceTitle, contains('Read-Only'));
      });
      testWidgets(
        '3. EnterpriseBlueprintEditionsCard renders Edition chips, Industry Blueprints & Provision button',
        (tester) async {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: EnterpriseBlueprintEditionsCard(
                    businessId: 'biz_v41_ui',
                    bossName: 'Director Tariq',
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            find.byKey(const Key('enterprise_blueprint_editions_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('apply_industry_blueprint_btn')),
            findsOneWidget,
          );
          expect(find.text('ENTERPRISE (10 Caps)'), findsOneWidget);
        },
      );
    },
  );
}
