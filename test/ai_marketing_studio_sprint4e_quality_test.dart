import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_export_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/services/campaign_validation_service.dart';
import 'package:tmg_app/models/catalog_item_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('Sprint 4E: 3-Layer Quality Engine & Multilingual RTL/PDF Generation', () {
    test('Detects storyboard timeline gaps and prevents editorial score from overriding factual errors', () {
      final now = DateTime.utc(2026, 12, 24);
      final gappedCampaign = MarketingCampaign(
        campaignId: 'cmp_gap_1',
        businessId: 'biz_qual_01',
        status: MarketingCampaignStatus.generated,
        title: 'Honey Promo',
        platform: 'tiktok',
        language: 'en',
        durationSeconds: 30,
        headline: 'Pearl Valley Organics Raw Forest Honey 500g',
        caption:
            'Get Raw Forest Honey 500g for 30000 UGX at Pearl Valley Organics!',
        callToAction: 'WhatsApp +256772112233',
        productSnapshot: product,
        scenes: const [
          CampaignScene(
            startSeconds: 0,
            endSeconds: 10,
            visualDirection: 'Opening jar shot',
            voiceover: 'Pure honey from Pearl Valley Organics.',
            onScreenText: '30000 UGX',
          ),
          CampaignScene(
            startSeconds: 15, // 5-second timeline gap (10s -> 15s)
            endSeconds: 30,
            visualDirection: 'Order callout',
            voiceover: 'WhatsApp +256772112233',
            onScreenText: '+256772112233',
          ),
        ],
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final report = CampaignValidationService.evaluate(
        campaign: gappedCampaign,
        brand: brand,
      );
      expect(report.passedDeterministicChecks, isFalse);
      expect(
        report.blockingErrors.any((e) => e.contains('Timeline gap detected')),
        isTrue,
      );
    });

    test('Flags stale product snapshots older than 24 hours for refresh before approval', () {
      final oldCapture = DateTime.utc(2026, 12, 20);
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
        createdAtUtc: DateTime.utc(2026, 12, 24),
        updatedAtUtc: DateTime.utc(2026, 12, 24),
      );

      final report = CampaignValidationService.evaluate(
        campaign: cmp,
        brand: brand,
        referenceUtc: DateTime.utc(2026, 12, 24),
      );
      expect(report.passedDeterministicChecks, isTrue);
      expect(
        report.editorialWarnings.any((w) => w.contains('older than 24 hours')),
        isTrue,
      );
    });

    test('Generates localized drafts and valid PDF bytes across English, Arabic, Swahili, and Luganda', () async {
      for (final lang in <String>['en', 'ar', 'sw', 'lg']) {
        final draft = await MarketingAiService.generateCampaign(
          request: MarketingCampaignRequest(
            campaignId: 'cmp_lang_$lang',
            businessId: 'biz_qual_01',
            platform: 'whatsapp',
            language: lang,
            durationSeconds: 15,
            productSnapshot: product,
          ),
          brand: brand,
          forceOffline: true,
        );
        expect(draft.qualityReport?.passedDeterministicChecks, isTrue);
        expect(draft.headline, contains('Pearl Valley Organics'));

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
