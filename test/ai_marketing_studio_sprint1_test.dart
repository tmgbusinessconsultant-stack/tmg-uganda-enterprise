import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/services/campaign_validation_service.dart';
import 'package:tmg_app/models/catalog_item_model.dart';

void main() {
  group(
    'Sprint 1: TMG AI Marketing Studio Domain & Quality Assurance Engine',
    () {
      final brand = MarketingBrandProfile(
        businessId: 'biz_doha_01',
        businessName: 'Doha Fresh Kitchen',
        tagline: 'Farm-to-Table Excellence',
        preferredLanguage: 'en',
        contactPhone: '+97470454450',
        updatedAtUtc: DateTime.utc(2026, 12, 23),
      );

      test('MarketingProductSnapshot blocks cross-tenant product access', () {
        final foreignItem = CatalogItemModel(
          id: 'itm_foreign',
          businessId: 'biz_other_99',
          branchId: 'br_1',
          name: 'Foreign Item',
          sellingPriceUGX: 50,
          currencyCode: 'QAR',
        );

        expect(
          () => MarketingProductSnapshot.fromCatalogItem(
            foreignItem,
            businessId: 'biz_doha_01',
          ),
          throwsStateError,
        );
      });

      test('Quality Engine passes accurate grounded campaign with valid price, currency, and scene timeline', () {
        final item = CatalogItemModel(
          id: 'itm_01',
          businessId: 'biz_doha_01',
          branchId: 'br_1',
          name: 'Organic Saffron Box',
          sellingPriceUGX: 120,
          currencyCode: 'QAR',
          stockQty: 25,
        );
        final snap = MarketingProductSnapshot.fromCatalogItem(
          item,
          businessId: 'biz_doha_01',
        );
        final campaign = MarketingCampaign(
          campaignId: 'cmp_01',
          businessId: 'biz_doha_01',
          title: 'Saffron Promo',
          platform: 'instagram_reels',
          language: 'en',
          durationSeconds: 15,
          headline: 'Pure Organic Saffron Box by Doha Fresh Kitchen',
          caption: 'Get authentic Organic Saffron Box today for only 120 QAR.',
          whatsappMessage:
              'Order Organic Saffron Box (120 QAR) from Doha Fresh Kitchen!',
          callToAction: 'Message +97470454450 to order now',
          productSnapshot: snap,
          scenes: const [
            CampaignScene(
              startSeconds: 0,
              endSeconds: 5,
              visualDirection: 'Close-up macro shot of golden saffron threads',
              voiceover: 'Elevate every dish with Doha Fresh Kitchen Organic Saffron Box.',
              onScreenText: 'Pure Saffron • 120 QAR',
            ),
            CampaignScene(
              startSeconds: 5,
              endSeconds: 15,
              visualDirection: 'Chef plating dish with WhatsApp CTA overlay',
              voiceover: 'Order now for 120 QAR with same-day delivery.',
              onScreenText: 'Order Now: +97470454450',
            ),
          ],
          createdAtUtc: DateTime.utc(2026, 12, 23),
          updatedAtUtc: DateTime.utc(2026, 12, 23),
        );

        final report = CampaignValidationService.evaluate(
          campaign: campaign,
          brand: brand,
        );
        expect(report.passedDeterministicChecks, isTrue);
        expect(report.blockingErrors, isEmpty);
        expect(report.qualityScore, greaterThanOrEqualTo(90));
      });

      test('Quality Engine blocks fabricated price, wrong currency, expired offer, and invalid scene timing', () {
        final expiredItem = CatalogItemModel(
          id: 'itm_exp',
          businessId: 'biz_doha_01',
          branchId: 'br_1',
          name: 'Seasonal Juice Pack',
          sellingPriceUGX: 45,
          currencyCode: 'QAR',
          expiryDate: DateTime.now().subtract(const Duration(days: 2)),
        );
        final snap = MarketingProductSnapshot.fromCatalogItem(
          expiredItem,
          businessId: 'biz_doha_01',
        );
        final badCampaign = MarketingCampaign(
          campaignId: 'cmp_bad',
          businessId: 'biz_doha_01',
          title: 'Bad Ad',
          platform: 'tiktok',
          language: 'en',
          durationSeconds: 15,
          headline: 'Miracle cure drink!',
          caption: 'Only 10 USD today!',
          callToAction: 'Buy now',
          productSnapshot: snap,
          scenes: const [
            CampaignScene(
              startSeconds: 5,
              endSeconds: 2,
              visualDirection: '',
              voiceover: '',
              onScreenText: 'Bad timing',
            ),
          ],
          createdAtUtc: DateTime.utc(2026, 12, 23),
          updatedAtUtc: DateTime.utc(2026, 12, 23),
        );

        final report = CampaignValidationService.evaluate(
          campaign: badCampaign,
          brand: brand,
        );
        expect(report.passedDeterministicChecks, isFalse);
        expect(report.blockingErrors.any((e) => e.contains('expired')), isTrue);
        expect(report.blockingErrors.any((e) => e.contains('45 QAR')), isTrue);
        expect(
          report.blockingErrors.any((e) => e.contains('invalid timing')),
          isTrue,
        );
        expect(
          report.blockingErrors.any((e) => e.contains('miracle cure')),
          isTrue,
        );
      });
    },
  );
}
