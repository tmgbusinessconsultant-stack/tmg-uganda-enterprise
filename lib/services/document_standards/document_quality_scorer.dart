import 'ai_document_design_registry.dart';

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
  final List<String> missingSections;
  final int threshold;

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
    this.missingSections = const <String>[],
    this.threshold = 85,
  });
}

class DocumentQualityScorer {
  static const int clientReadyThreshold = 85; // legacy default only

  static final RegExp emojiPattern = RegExp(
    r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE00}-\u{FE0F}]',
    unicode: true,
  );

  static DocumentQualityScore evaluate({
    required String slug,
    required String content,
  }) {
    final design = AiDocumentDesignRegistry.bySlug(slug);
    final lower = content.toLowerCase();
    final threshold = design.minClientReadyScore;

    // Structure: executive summary only where the scenario needs it.
    final needsExecSummary = switch (design.family) {
      AiDocFamily.board || AiDocFamily.commercial || AiDocFamily.audit => true,
      _ => false,
    };
    final hasNumberedSections = RegExp(r'(^|\n)\s*\d+[\.\)]\s+[A-Za-z]')
        .hasMatch(content);
    final hasExecSummary =
        lower.contains('executive summary') ||
        lower.contains('executive snapshot');
    final hasTable =
        content.contains('|') && RegExp(r'\|\s*-{3,}').hasMatch(content);
    var structure = hasNumberedSections ? 50 : 25;
    structure += needsExecSummary ? (hasExecSummary ? 30 : 0) : 30;
    structure += design.requiresTable ? (hasTable ? 20 : 0) : 20;
    structure = structure.clamp(0, 100);

    // Completeness: no free floor. 0 matched = 0.
    final missing = <String>[];
    var matched = 0;
    for (final kw in design.requiredSections) {
      if (lower.contains(kw.toLowerCase())) {
        matched++;
      } else {
        missing.add(kw);
      }
    }
    final completeness = design.requiredSections.isEmpty
        ? 100
        : (matched / design.requiredSections.length * 100).round();

    // Readability: emoji, shouting, walls of text.
    final lines = content.split('\n').where((l) => l.trim().isNotEmpty);
    final avgLine = lines.isEmpty
        ? 0
        : lines.fold<int>(0, (a, l) => a + l.length) ~/ lines.length;
    var readability = 100;
    if (emojiPattern.hasMatch(content)) readability -= 25;
    if (avgLine > 220) readability -= 20;
    if (content.length < 400) readability -= 20;
    readability = readability.clamp(0, 100);

    // Compliance + critical defects.
    final criticalIssues = <String>[];
    for (final c in design.criticalSections) {
      if (!lower.contains(c.toLowerCase())) {
        criticalIssues.add('Missing critical section: $c');
      }
    }
    if (RegExp(
      r'\[(TODO|INSERT|PLACEHOLDER|TBD)[^\]]*\]',
      caseSensitive: false,
    ).hasMatch(content)) {
      criticalIssues.add('Unreplaced template placeholder detected');
    }
    if (lower.contains('pbkdf2:') ||
        lower.contains('sha256:') ||
        lower.contains('adminmasterpin')) {
      criticalIssues.add('Sensitive credential artifact detected');
    }
    if (lower.contains('55,000,000 ugx') || lower.contains(r'$22,000 / mo')) {
      criticalIssues.add('Unverified sample currency figure detected');
    }
    if (design.signatureBlock &&
        !lower.contains('signature') &&
        !lower.contains('signed')) {
      criticalIssues.add('Missing signature block');
    }
    if (design.approvalBlock &&
        !lower.contains('approval') &&
        !lower.contains('approved by')) {
      criticalIssues.add('Missing approval block');
    }
    final compliance = (100 - criticalIssues.length * 20).clamp(0, 100);

    final overall =
        ((structure * 0.25) +
                (completeness * 0.35) +
                (readability * 0.15) +
                (compliance * 0.25))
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
    final clientReady = !hasCriticalDefect && overall >= threshold;
    final readiness = hasCriticalDefect
        ? 'Draft Only (Critical Issue)'
        : (clientReady ? 'Client Ready' : 'Draft Only (Below $threshold Gate)');

    return DocumentQualityScore(
      structureScore: structure,
      completenessScore: completeness,
      readabilityScore: readability,
      complianceScore: compliance,
      overallScore: overall,
      grade: grade,
      isClientReady: clientReady,
      readinessStatus: readiness,
      hasCriticalDefect: hasCriticalDefect,
      criticalIssues: criticalIssues,
      missingSections: missing,
      threshold: threshold,
    );
  }

  static String formatQualityFooter(DocumentQualityScore score) {
    final missing = score.missingSections.isEmpty
        ? 'None'
        : score.missingSections.join(', ');
    final critical = score.criticalIssues.isEmpty
        ? 'None'
        : score.criticalIssues.join('; ');
    return '''

TMG AI QUALITY SCORE

Structure: ${score.structureScore}/100
Completeness: ${score.completenessScore}/100
Readability: ${score.readabilityScore}/100
Compliance: ${score.complianceScore}/100
Overall Quality Score: ${score.overallScore}/100 (Gate: ${score.threshold})
Overall Grade: ${score.grade}
Release Gate: ${score.readinessStatus}
Missing Sections: $missing
Critical Issues: $critical
================================================================================''';
  }
}
