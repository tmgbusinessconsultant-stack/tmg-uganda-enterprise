import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';

void main() {
  test('Company Policy meets >= 90/100 standard with governance metadata & change history', () async {
    final res = await TmgAiToolsEngine.generate(
      slug: 'company-policies',
      userInput:
          'Enterprise cash handling, discounting, and access control policy',
      marketConfig: MarketConfig.globalConfig,
    );
    final doc = res.output;

    expect(doc.contains('Executive Summary'), isTrue);
    expect(doc.contains('Policy Owner'), isTrue);
    expect(doc.contains('Review Cycle'), isTrue);
    expect(doc.contains('Version Number'), isTrue);
    expect(doc.contains('Approval Authority'), isTrue);
    expect(doc.contains('Exceptions Process'), isTrue);
    expect(doc.contains('Regulatory References'), isTrue);
    expect(doc.contains('Document Change History'), isTrue);
    expect(doc.contains('Risk Analysis'), isTrue);
    expect(doc.contains('Recommendations'), isTrue);
    expect(doc.contains('Implementation Plan'), isTrue);

    final score = DocumentQualityScorer.evaluate(
      slug: 'company-policies',
      content: doc,
    );
    expect(score.overallScore, greaterThanOrEqualTo(90));
  });
}
