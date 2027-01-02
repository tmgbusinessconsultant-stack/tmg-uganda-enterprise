import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';

void main() {
  test('Consulting Proposal meets >= 90/100 enterprise standard with scope governance', () async {
    final res = await TmgAiToolsEngine.generate(
      slug: 'proposal-packs',
      userInput: 'Enterprise ERP rollout for multi-branch retail group',
      marketConfig: MarketConfig.globalConfig,
    );
    final doc = res.output;

    expect(doc.contains('Executive Summary'), isTrue);
    expect(doc.contains('Success Metrics'), isTrue);
    expect(doc.contains('Acceptance Testing'), isTrue);
    expect(doc.contains('Out Of Scope Activities'), isTrue);
    expect(doc.contains('Client Responsibilities'), isTrue);
    expect(doc.contains('Project Assumptions'), isTrue);
    expect(doc.contains('Change Request Process'), isTrue);
    expect(doc.contains('Risk'), isTrue);
    expect(doc.contains('Recommendations'), isTrue);
    expect(doc.contains('Implementation Plan'), isTrue);

    final score = DocumentQualityScorer.evaluate(
      slug: 'proposal-packs',
      content: doc,
    );
    expect(score.overallScore, greaterThanOrEqualTo(90));
  });
}
