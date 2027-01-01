import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/services/analytics/tmg_ai_tools_engine.dart';
import 'package:tmg_app/services/document_standards/document_quality_scorer.dart';

void main() {
  test('Commercial Contract meets >= 90/100 standard and includes mandatory legal counsel notice', () async {
    final res = await TmgAiToolsEngine.generate(
      slug: 'business-contracts',
      userInput: 'Annual managed IT and cloud infrastructure service agreement',
      marketConfig: MarketConfig.globalConfig,
    );
    final doc = res.output;

    expect(doc.contains('Executive Summary'), isTrue);
    expect(doc.contains('Definitions'), isTrue);
    expect(doc.contains('Force Majeure'), isTrue);
    expect(doc.contains('Data Protection'), isTrue);
    expect(doc.contains('Limitation of Liability'), isTrue);
    expect(doc.contains('Entire Agreement'), isTrue);
    expect(doc.contains('Severability'), isTrue);
    expect(doc.contains('Jurisdiction'), isTrue);
    expect(doc.contains('Amendments'), isTrue);
    expect(doc.contains('Risk Analysis'), isTrue);
    expect(doc.contains('Recommendations'), isTrue);
    expect(doc.contains('Implementation Plan'), isTrue);
    expect(
      doc.contains(
        'It must be reviewed by qualified legal counsel before execution.',
      ),
      isTrue,
    );

    final score = DocumentQualityScorer.evaluate(
      slug: 'business-contracts',
      content: doc,
    );
    expect(score.overallScore, greaterThanOrEqualTo(90));
  });
}
