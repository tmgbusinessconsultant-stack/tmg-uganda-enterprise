import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_template_repository.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_ai_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/services/marketing_export_service.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_models.dart';
import 'package:tmg_app/features/ai_marketing_studio/domain/models/marketing_template.dart';

void main() {
  test(
    'Phase 3: Template repository covers all 8 business categories cleanly',
    () {
      const repo = MarketingTemplateRepository();
      final all = repo.listAll();
      expect(all.length, greaterThanOrEqualTo(8));
      for (final cat in MarketingTemplateCategory.values) {
        final matches = repo.listByCategory(cat);
        expect(
          matches,
          isNotEmpty,
          reason: 'Missing template for ${cat.label}',
        );
      }
    },
  );

  test('Phase 5: buildCampaignDeliveryZip packages PDF, JSON, PNG, JPEG, and valid SHA256SUMS.txt', () async {
    final brand = MarketingBrandProfile(
      businessId: 'biz_zip_01',
      businessName: 'Al Sadd Artisan Bakery',
      tagline: 'Baked Fresh Every Morning',
      primaryHex: '#0A192F',
      accentHex: '#D4AF37',
      contactPhone: '+97470454450',
      updatedAtUtc: DateTime.utc(2026, 12, 25),
    );
    const req = MarketingCampaignRequest(
      campaignId: 'cmp_zip_01',
      businessId: 'biz_zip_01',
      platform: 'instagram_reels',
      language: 'en',
      objective: 'Weekend Flash Offer',
      durationSeconds: 15,
    );
    final campaign = await MarketingAiService.generateCampaign(
      request: req,
      brand: brand,
      forceOffline: true,
    );

    final zipBytes = await MarketingExportService.buildCampaignDeliveryZip(
      campaign: campaign,
      brand: brand,
      marketConfig: MarketConfig.globalConfig,
      previewScaleGraphics: true,
    );
    expect(zipBytes.length, greaterThan(1000));

    final archive = ZipDecoder().decodeBytes(zipBytes);
    final names = archive.files.map((f) => f.name).toSet();
    expect(
      names,
      containsAll([
        'campaign_brief.pdf',
        'campaign.json',
        'creative_square_1x1.png',
        'creative_square_1x1.jpg',
        'SHA256SUMS.txt',
      ]),
    );

    final jsonFile = archive.files.firstWhere((f) => f.name == 'campaign.json');
    final decodedJson = jsonDecode(
      utf8.decode(jsonFile.content as List<int>),
    ) as Map<String, dynamic>;
    expect(decodedJson['contentSha256'], campaign.computeContentHash());

    final sumsFile = archive.files.firstWhere(
      (f) => f.name == 'SHA256SUMS.txt',
    );
    final sumsText = utf8.decode(sumsFile.content as List<int>);
    expect(sumsText, contains('*campaign_brief.pdf'));
    expect(sumsText, contains('*creative_square_1x1.png'));
    expect(sumsText, contains('*creative_square_1x1.jpg'));
  });
}
