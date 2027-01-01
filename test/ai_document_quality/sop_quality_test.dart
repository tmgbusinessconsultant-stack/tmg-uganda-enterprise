import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';

void main() {
  test('SOP Builder meets >= 95/100 ISO-grade standard with KPIs, exceptions & audit evidence', () async {
    final res = await TmgAiToolsEngine.generate(
      slug: 'sop-builder',
      userInput: 'Daily POS Shift Closing and Cash Reconciliation',
      marketConfig: MarketConfig.globalConfig,
    );
    final doc = res.output;
    expect(doc.contains('Executive Summary'), isTrue);
    expect(doc.contains('Purpose'), isTrue);
    expect(doc.contains('Scope'), isTrue);
    expect(doc.contains('Definitions'), isTrue);
    expect(doc.contains('Prerequisites'), isTrue);
    expect(doc.contains('Required Tools'), isTrue);
    expect(doc.contains('Performance KPIs'), isTrue);
    expect(doc.contains('Exception Handling'), isTrue);
    expect(doc.contains('Audit Evidence Required'), isTrue);
    expect(doc.contains('Version Control'), isTrue);
    expect(doc.contains('Risk'), isTrue);
    expect(doc.contains('Recommendations'), isTrue);
    expect(doc.contains('Implementation Plan'), isTrue);
    final score = DocumentQualityScorer.evaluate(
      slug: 'sop-builder',
      content: doc,
    );
    expect(score.overallScore, greaterThanOrEqualTo(95));
  });
}
