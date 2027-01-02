import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';

void main() {
  test('Enterprise Risk Register meets >= 95/100 standard with control effectiveness & residual ratings', () async {
    final res = await TmgAiToolsEngine.generate(
      slug: 'risk-management',
      userInput: 'Multi-branch retail and supply chain risk register',
      marketConfig: MarketConfig.globalConfig,
    );
    final doc = res.output;

    expect(doc.contains('Executive Summary'), isTrue);
    expect(doc.contains('Risk ID'), isTrue);
    expect(doc.contains('Risk Owner'), isTrue);
    expect(doc.contains('Current Control Effectiveness'), isTrue);
    expect(doc.contains('Target Resolution Date'), isTrue);
    expect(doc.contains('Residual Risk Rating'), isTrue);
    expect(doc.contains('Review Frequency'), isTrue);
    expect(doc.contains('Risk Analysis'), isTrue);
    expect(doc.contains('Recommendations'), isTrue);
    expect(doc.contains('Implementation Plan'), isTrue);
    final score = DocumentQualityScorer.evaluate(
      slug: 'risk-management',
      content: doc,
    );
    expect(score.overallScore, greaterThanOrEqualTo(95));
  });
}
