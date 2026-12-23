class DocumentQualityScore {
  final int structureScore;
  final int completenessScore;
  final int readabilityScore;
  final int complianceScore;
  final int overallScore;
  final String grade;
  final bool isClientReady;
  final String readinessStatus;
  final bool hasCriticalDefect;
  final List<String> criticalIssues;

  const DocumentQualityScore({
    required this.structureScore,
    required this.completenessScore,
    required this.readabilityScore,
    required this.complianceScore,
    required this.overallScore,
    required this.grade,
    required this.isClientReady,
    required this.readinessStatus,
    this.hasCriticalDefect = false,
    this.criticalIssues = const <String>[],
  });
}

class DocumentQualityScorer {
  static const int clientReadyThreshold = 85;

  static final RegExp emojiPattern = RegExp(
    r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE00}-\u{FE0F}]',
    unicode: true,
  );

  static DocumentQualityScore evaluate({
    required String slug,
    required String content,
  }) {
    final lower = content.toLowerCase();

    final hasNumberedSections =
        RegExp(r'(^|\n)\s*\d+[\.\)]\s+[A-Za-z]').hasMatch(content);
    final hasExecutiveSummary =
        lower.contains('executive summary') || lower.contains('executive snapshot');
    final structure = (hasNumberedSections ? 55 : 35) +
        (hasExecutiveSummary ? 25 : 10) +
        (content.length > 900 ? 18 : 12);

    final requiredKeywords = _requiredKeywordsFor(slug);
    int matched = 0;
    for (final kw in requiredKeywords) {
      if (lower.contains(kw)) matched++;
    }
    final ratio =
        requiredKeywords.isEmpty ? 1.0 : (matched / requiredKeywords.length);
    final completeness = (60 + (ratio * 38)).round().clamp(0, 100);

    final hasEmoji = emojiPattern.hasMatch(content);
    final readability = (hasEmoji ? 78 : 96).clamp(0, 100);

    final hasHardcodedSample =
        lower.contains('55,000,000 ugx') || lower.contains(r'$22,000 / mo');
    final needsLegalFooter = slug == 'business-contracts';
    final hasLegalFooter = lower.contains('qualified legal counsel');
    final criticalIssues = <String>[];
    if (RegExp(r'\[(TODO|INSERT|PLACEHOLDER|TBD)[^\]]*\]', caseSensitive: false).hasMatch(content)) {
      criticalIssues.add('Unreplaced template placeholder detected');
    }
    if (lower.contains('pbkdf2:') || lower.contains('sha256:') || lower.contains('adminmasterpin')) {
      criticalIssues.add('Sensitive credential artifact detected');
    }
    if (hasHardcodedSample) {
      criticalIssues.add('Unverified sample currency figure detected');
    }

    int compliance = 95;
    if (hasHardcodedSample) compliance -= 25;
    if (needsLegalFooter && !hasLegalFooter) compliance -= 20;
    if (criticalIssues.isNotEmpty) compliance -= 25;
    compliance = compliance.clamp(0, 100);

    final overall = ((structure.clamp(0, 100) * 0.25) +
            (completeness * 0.35) +
            (readability * 0.20) +
            (compliance * 0.20))
        .round()
        .clamp(0, 100);

    final grade = overall >= 95
        ? 'A+'
        : overall >= 90
            ? 'A'
            : overall >= 85
                ? 'B+'
                : overall >= 80
                    ? 'B'
                    : overall >= 70
                        ? 'C'
                        : 'FAIL';

    final hasCriticalDefect = criticalIssues.isNotEmpty;
    final clientReady = !hasCriticalDefect && overall >= clientReadyThreshold;
    final readiness = hasCriticalDefect
        ? 'Draft Only (Critical Factual/Privacy Issue)'
        : (clientReady ? 'Client Ready' : 'Draft Only (Below Quality Gate)');

    return DocumentQualityScore(
      structureScore: structure.clamp(0, 100),
      completenessScore: completeness,
      readabilityScore: readability,
      complianceScore: compliance,
      overallScore: overall,
      grade: grade,
      isClientReady: clientReady,
      readinessStatus: readiness,
      hasCriticalDefect: hasCriticalDefect,
      criticalIssues: criticalIssues,
    );
  }

  static List<String> _requiredKeywordsFor(String slug) {
    switch (slug) {
      case 'business-plan':
        return [
          'executive summary',
          'problem',
          'solution',
          'market',
          'competitor',
          'persona',
          'revenue model',
          'cost structure',
          'capital requirements',
          'funding request',
          'break-even',
          'swot',
          'risk',
          'implementation',
          'recommendation',
        ];
      case 'proposal-packs':
        return [
          'executive summary',
          'scope',
          'deliverables',
          'timeline',
          'success metrics',
          'acceptance',
          'out of scope',
          'client responsibilities',
          'assumptions',
          'change',
        ];
      case 'business-contracts':
        return [
          'definitions',
          'parties',
          'scope',
          'payment',
          'confidentiality',
          'data protection',
          'liability',
          'force majeure',
          'termination',
          'governing law',
          'qualified legal counsel',
        ];
      case 'sop-builder':
        return [
          'purpose',
          'scope',
          'definitions',
          'prerequisites',
          'required tools',
          'procedure',
          'kpi',
          'exception',
          'audit',
        ];
      case 'company-policies':
      case 'policy-risk-suite':
        return [
          'policy owner',
          'review cycle',
          'version',
          'approval authority',
          'exceptions',
          'regulatory',
          'change history',
        ];
      case 'risk-management':
        return [
          'risk id',
          'likelihood',
          'impact',
          'risk rating',
          'risk owner',
          'control effectiveness',
          'target resolution',
          'residual risk',
          'review frequency',
        ];
      default:
        return ['executive summary', 'recommendation'];
    }
  }

  static String formatQualityFooter(DocumentQualityScore score) {
    return '''

TMG AI QUALITY SCORE

Structure: ${score.structureScore}/100
Completeness: ${score.completenessScore}/100
Readability: ${score.readabilityScore}/100
Compliance: ${score.complianceScore}/100
Overall Quality Score: ${score.overallScore}/100
Overall Grade: ${score.grade}
Release Gate: ${score.readinessStatus}
================================================================================''';
  }
}
