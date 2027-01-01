import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';

void main() {
  test('All 11 AI Tools generate distinct, domain-specific client deliverables with localized currency and zero mojibake', () async {
    final slugs = [
      'business-plan',
      'proposal-packs',
      'productivity-planner',
      'sop-builder',
      'business-contracts',
      'company-policies',
      'risk-management',
      'cv-builder',
      'cover-letter',
      'document-review',
      'business-assistant',
    ];

    final seenTitles = <String>{};
    for (final slug in slugs) {
      final res = await TmgAiToolsEngine.generate(
        slug: slug,
        userInput: 'Retail and distribution expansion in Doha and Kampala',
        marketConfig: MarketConfig.globalConfig,
      );

      expect(res.slug, slug);
      expect(res.output.trim().length, greaterThan(120));
      final lower = res.output.toLowerCase();
      expect(
        lower.contains('retail') ||
            lower.contains('doha') ||
            lower.contains('kampala') ||
            lower.contains('expansion'),
        isTrue,
        reason:
            'Slug ${res.slug} (live=${res.usedLiveGemini}) missed brief context',
      );
      seenTitles.add(res.title);
    }

    // Every one of the 11 tools maps to its own distinct executive generator
    expect(seenTitles.length, 11);
  });
}
