import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';

void main() {
  test('Business Plan meets >= 95/100 enterprise standard with zero hardcoded financial forecasts', () async {
    final res = await TmgAiToolsEngine.generate(
      slug: 'business-plan',
      userInput: 'Regional B2B logistics and cold-chain distribution platform',
      marketConfig: MarketConfig.globalConfig,
    );
    final doc = res.output;

    expect(doc.contains('TMG Enterprise AI Studio'), isTrue);
    expect(doc.contains('EXECUTIVE SNAPSHOT'), isTrue);
    expect(doc.contains('Executive Summary'), isTrue);
    expect(doc.contains('Problem Statement'), isTrue);
    expect(doc.contains('Market Size Analysis'), isTrue);
    expect(doc.contains('Customer Personas'), isTrue);
    expect(doc.contains('Competitor Analysis'), isTrue);
    expect(doc.contains('Revenue Model'), isTrue);
    expect(doc.contains('Cost Structure'), isTrue);
    expect(doc.contains('Capital Requirements'), isTrue);
    expect(doc.contains('Funding Request'), isTrue);
    expect(doc.contains('Break-Even Analysis'), isTrue);
    expect(doc.contains('SWOT Analysis'), isTrue);
    expect(doc.contains('Risk Analysis'), isTrue);
    expect(doc.contains('Implementation Plan'), isTrue);
    expect(doc.contains('Exit Strategy'), isTrue);
    expect(doc.contains('Recommendations'), isTrue);
    expect(doc.contains('DOCUMENT CONTROL & VERSION HISTORY'), isTrue);

    expect(doc.contains(r'$22,000 / mo'), isFalse);
    expect(doc.contains('55,000,000 UGX'), isFalse);
    expect(doc.contains('52% Gross Margin'), isFalse);

    final score = DocumentQualityScorer.evaluate(
      slug: 'business-plan',
      content: doc,
    );
    expect(score.overallScore, greaterThanOrEqualTo(95));
  });
}
