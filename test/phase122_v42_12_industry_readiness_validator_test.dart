import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_blueprint_editions_card.dart';
import 'package:tmg_app/services/platform_core/enterprise_architecture_core.dart';
import 'package:tmg_app/services/platform_core/enterprise_blueprint_and_editions.dart';
void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_v420_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseEditionCatalog.resetForTesting();
    EnterpriseMetadataRegistry.resetForTesting();
  });
  group('v4.2.0: Canonical 12-Industry Blueprints & 7-Pillar Readiness Score Engine', () {
    test('1. Verifies all 12 canonical industry blueprints & detects Day-1 gaps before provisioning', () {
      expect(IndustryBlueprintRegistry.blueprints.length, 12);
      expect(IndustryBlueprintRegistry.byCode('PROFESSIONAL_SERVICES'), isNotNull);
      expect(IndustryBlueprintRegistry.byCode('DISTRIBUTION_WHOLESALE'), isNotNull);
      expect(IndustryBlueprintRegistry.byCode('NGO_NONPROFIT'), isNotNull);
      final chem = IndustryBlueprintRegistry.byCode('CHEMICAL_PROCESS_ENERGY')!;
      expect(chem.requiredDocuments, contains('Management of Change (MOC) Procedure'));
      expect(chem.requiredDocuments, contains('Permit To Work (PTW) Procedure'));
      expect(chem.requiredDocuments, contains('Lockout Tagout (LOTO) Procedure'));
      expect(chem.requiredAssetCategories, contains('Pressure Vessels'));
      // Fresh unprovisioned tenant has detectable Day-1 document & asset gaps
      const bizId = 'biz_v42_chem_fresh';
      final initialScore = IndustryReadinessScoreEngine.evaluateSector(
        businessId: bizId,
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
      );
      expect(initialScore.isLaunchReady, isFalse);
      expect(initialScore.missingItems, isNotEmpty);
      expect(initialScore.documentsCoveragePercent, 0);
    });
    test('2. 1-Tap Blueprint Provisioning brings Chemical & All 12 Sectors to 100% Day-1 Launch Ready', () async {
      const bizId = 'biz_v42_all12';
      for (final bp in IndustryBlueprintRegistry.blueprints) {
        await IndustryBlueprintRegistry.applyBlueprintToBusiness(
          businessId: bizId,
          industryCode: bp.industryCode,
          bossName: 'Director Tariq',
        );
      }
      final matrix = IndustryReadinessScoreEngine.evaluateAll12Sectors(bizId);
      expect(matrix.length, 12);
      for (final report in matrix) {
        expect(report.overallScorePercent, 100);
        expect(report.isLaunchReady, isTrue);
        expect(report.missingItems, isEmpty);
      }
    });
    testWidgets('3. EnterpriseBlueprintEditionsCard renders all 12 Industry chips & Day-1 Readiness Panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: EnterpriseBlueprintEditionsCard(
                businessId: 'biz_v42_ui',
                bossName: 'Director Tariq',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('industry_readiness_score_panel')), findsOneWidget);
      expect(find.byKey(const ValueKey('blueprint_chip_CHEMICAL_PROCESS_ENERGY')), findsOneWidget);
      expect(find.byKey(const ValueKey('blueprint_chip_NGO_NONPROFIT')), findsOneWidget);
    });
  });
}