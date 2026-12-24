import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_export_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/services/campaign_validation_service.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_s4e_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  final brand = MarketingBrandProfile(
    businessId: 'biz_qual_01',
    businessName: 'Pearl Valley Organics',
    contactPhone: '+256772112233',
    storefrontUrl: 'https://tmg.app',
    updatedAtUtc: DateTime.utc(2026, 12, 24),
  );

  final product = MarketingProductSnapshot.fromCatalogItem(
    CatalogItemModel(
      id: 'itm_honey_1',
      businessId: 'biz_qual_01',
      branchId: 'br_1',
      name: 'Raw Forest Honey 500g',
      sellingPriceUGX: 30000,
      currencyCode: 'UGX',
    ),
    businessId: 'biz_qual_01',
  );

  group('Sprint 4E: 3-Layer Quality Engine, Exact Duration, Stale Approval Gate & Multilingual Fallback', () {
    test('Blocks storyboard timeline gaps and incomplete target duration (22s vs 30s)', () {
      final now = DateTime.utc(2026, 12, 24);
      final incompleteDuration = MarketingCampaign(
        campaignId: 'cmp_short_1',
        businessId: 'biz_qual_01',
        status: MarketingCampaignStatus.generated,
        title: 'Honey Promo',
        platform: 'tiktok',
        language: 'en',
        durationSeconds: 30,
        headline: 'Pearl Valley Organics Raw Forest Honey 500g',
        caption: 'Get Raw Forest Honey 500g for 30,000 UGX at Pearl Valley Organics!',
        callToAction: 'WhatsApp +256772112233',
        productSnapshot: product,
        scenes: const [
          CampaignScene(
            startSeconds: 0,
            endSeconds: 10,
            visualDirection: 'Opening jar shot',
            voiceover: 'Pure honey from Pearl Valley Organics.',
            onScreenText: '30,000 UGX',
          ),
          CampaignScene(
            startSeconds: 10,
            endSeconds: 22, // Ends at 22s instead of 30s
            visualDirection: 'Order callout',
            voiceover: 'WhatsApp +256772112233',
            onScreenText: '+256772112233',
          ),
        ],
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final report = CampaignValidationService.evaluate(
        campaign: incompleteDuration,
        brand: brand,
      );
      expect(report.passedDeterministicChecks, isFalse);
      expect(
        report.blockingErrors.any(
          (e) => e.contains('Storyboard must end at exactly 30 seconds'),
        ),
        isTrue,
      );
    });

    test('Stale product snapshot (>24h) warns on draft but blocks human approval until refreshed', () async {
      final oldCapture = DateTime.now().toUtc().subtract(
        const Duration(hours: 30),
      );
      final staleSnap = MarketingProductSnapshot(
        productId: 'itm_honey_1',
        productName: 'Raw Forest Honey 500g',
        description: 'Pure honey',
        sellingPrice: 30000,
        currency: 'UGX',
        availability: 'IN_STOCK',
        businessId: 'biz_qual_01',
        branchId: 'br_1',
        capturedAtUtc: oldCapture,
        dataSource: 'verified_catalog',
      );

      final cmp = MarketingCampaign(
        campaignId: 'cmp_stale_1',
        businessId: 'biz_qual_01',
        title: 'Stale Snapshot Check',
        platform: 'whatsapp',
        language: 'en',
        durationSeconds: 15,
        headline: 'Pearl Valley Organics Honey',
        caption: 'Raw Forest Honey 500g at 30000 UGX',
        callToAction: 'WhatsApp +256772112233',
        productSnapshot: staleSnap,
        scenes: const [
          CampaignScene(
            startSeconds: 0,
            endSeconds: 15,
            visualDirection: 'Honey jar',
            voiceover: '30000 UGX at Pearl Valley Organics',
            onScreenText: '30000 UGX',
          ),
        ],
        createdAtUtc: DateTime.now().toUtc(),
        updatedAtUtc: DateTime.now().toUtc(),
      );

      final draftReport = CampaignValidationService.evaluate(
        campaign: cmp,
        brand: brand,
      );
      expect(draftReport.passedDeterministicChecks, isTrue);
      expect(
        draftReport.editorialWarnings.any(
          (w) => w.contains('older than 24 hours'),
        ),
        isTrue,
      );

      final repo = MarketingRepository(
        enableCloudSync: false,
        actorResolver: (bizId) async => VerifiedMarketingActor(
          uid: 'uid_owner_stale',
          businessId: bizId,
          role: EnterpriseRole.bossOwner,
        ),
      );
      await expectLater(
        repo.approveCampaign(campaign: cmp, brand: brand),
        throwsStateError,
      );
    });

    test('Generates authentic localized Arabic, Swahili, Luganda & English fallback copy and valid PDF bytes', () async {
      final expectedPhrases = <String, String>{
        'en': 'Discover Raw Forest Honey 500g',
        'ar': 'اكتشف Raw Forest Honey 500g',
        'sw': 'Pata Raw Forest Honey 500g',
        'lg': 'Funa Raw Forest Honey 500g',
      };

      for (final entry in expectedPhrases.entries) {
        final draft = await MarketingAiService.generateCampaign(
          request: MarketingCampaignRequest(
            campaignId: 'cmp_lang_${entry.key}',
            businessId: 'biz_qual_01',
            platform: 'whatsapp',
            language: entry.key,
            durationSeconds: 15,
            productSnapshot: product,
          ),
          brand: brand,
          forceOffline: true,
        );
        expect(draft.qualityReport?.passedDeterministicChecks, isTrue);
        expect(draft.caption, contains(entry.value));

        final pdfBytes = await MarketingExportService.buildCampaignPdfBytes(
          campaign: draft,
          brand: brand,
          marketConfig: MarketConfig.globalConfig,
        );
        expect(pdfBytes.length, greaterThan(500));
        expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
      }
    });
  });
}
