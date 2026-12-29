import 'document_branding_engine.dart';

enum AiDocFamily {
  board,
  commercial,
  legal,
  operations,
  governance,
  people,
  audit,
}

/// One spec per AI document. Prompt, quality scorer and PDF renderer
/// must all read this registry. AI fills sections, never layout.
class AiDocumentDesign {
  final String slug;
  final AiDocFamily family;
  final bool coverPage;
  final bool signatureBlock;
  final bool approvalBlock;
  final List<String> requiredSections;
  final List<String> criticalSections; // missing = critical defect
  final bool requiresTable;
  int get minClientReadyScore => switch (family) {
    AiDocFamily.legal || AiDocFamily.governance => 90,
    AiDocFamily.board || AiDocFamily.commercial || AiDocFamily.audit => 85,
    AiDocFamily.operations => 80,
    AiDocFamily.people => 75,
  };
  const AiDocumentDesign({
    required this.slug,
    required this.family,
    required this.requiredSections,
    this.coverPage = true,
    this.signatureBlock = false,
    this.approvalBlock = false,
    this.criticalSections = const [],
    this.requiresTable = false,
  });
  DocumentClassification get classification =>
      DocumentBrandingEngine.resolveClassification(slug);
  String get typeCode => DocumentBrandingEngine.typeCodeForSlug(slug);
}

class AiDocumentDesignRegistry {
  static const List<AiDocumentDesign> all = [
    AiDocumentDesign(
      slug: 'business-plan',
      family: AiDocFamily.board,
      approvalBlock: true,
      requiredSections: [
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
      ],
    ),
    AiDocumentDesign(
      slug: 'business-assistant',
      family: AiDocFamily.board,
      requiredSections: [
        'executive summary',
        'situation',
        'options',
        'financial impact',
        'risk',
        'recommendation',
        'next steps',
      ],
    ),
    AiDocumentDesign(
      slug: 'proposal-packs',
      family: AiDocFamily.commercial,
      signatureBlock: true,
      requiredSections: [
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
      ],
    ),
    AiDocumentDesign(
      slug: 'business-contracts',
      family: AiDocFamily.legal,
      signatureBlock: true,
      requiredSections: [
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
      ],
    ),
    AiDocumentDesign(
      slug: 'sop-builder',
      family: AiDocFamily.operations,
      approvalBlock: true,
      requiredSections: [
        'purpose',
        'scope',
        'definitions',
        'prerequisites',
        'required tools',
        'procedure',
        'kpi',
        'exception',
        'audit',
      ],
    ),
    AiDocumentDesign(
      slug: 'productivity-planner',
      family: AiDocFamily.operations,
      requiredSections: [
        'objective',
        'key results',
        'initiatives',
        'owner',
        'timeline',
        'kpi',
        'risk',
        'review cadence',
      ],
    ),
    AiDocumentDesign(
      slug: 'company-policies',
      family: AiDocFamily.governance,
      approvalBlock: true,
      requiredSections: [
        'policy owner',
        'review cycle',
        'version',
        'approval authority',
        'exceptions',
        'regulatory',
        'change history',
      ],
    ),
    AiDocumentDesign(
      slug: 'policy-risk-suite',
      family: AiDocFamily.governance,
      approvalBlock: true,
      requiredSections: [
        'policy owner',
        'review cycle',
        'version',
        'approval authority',
        'exceptions',
        'regulatory',
        'change history',
        'risk register',
      ],
    ),
    AiDocumentDesign(
      slug: 'risk-management',
      family: AiDocFamily.governance,
      approvalBlock: true,
      requiredSections: [
        'risk id',
        'likelihood',
        'impact',
        'risk rating',
        'risk owner',
        'control effectiveness',
        'target resolution',
        'residual risk',
        'review frequency',
      ],
    ),
    AiDocumentDesign(
      slug: 'document-review',
      family: AiDocFamily.audit,
      requiredSections: [
        'executive summary',
        'scope',
        'findings',
        'severity',
        'evidence',
        'recommendation',
        'compliance',
      ],
    ),
    AiDocumentDesign(
      slug: 'cv-builder',
      family: AiDocFamily.people,
      coverPage: false,
      requiredSections: [
        'summary',
        'experience',
        'skills',
        'education',
        'achievements',
      ],
    ),
    AiDocumentDesign(
      slug: 'cover-letter',
      family: AiDocFamily.people,
      coverPage: false,
      signatureBlock: true,
      requiredSections: ['introduction', 'experience', 'value', 'closing'],
    ),
  ];

  static AiDocumentDesign bySlug(String slug) => all.firstWhere(
    (d) => d.slug == slug,
    orElse: () => const AiDocumentDesign(
      slug: 'generic',
      family: AiDocFamily.board,
      requiredSections: ['executive summary', 'recommendation'],
    ),
  );

  /// Missing required sections in generated content, for scorer + retry.
  static List<String> missingSections(String slug, String content) {
    final lower = content.toLowerCase();
    return bySlug(slug).requiredSections
        .where((s) => !lower.contains(s))
        .toList();
  }
}
