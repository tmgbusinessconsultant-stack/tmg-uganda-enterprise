import pathlib
# Formatter: expose score
p = pathlib.Path('lib/services/document_standards/enterprise_document_formatter.dart'); s = p.read_text()
s = s.replace('''  static String formatDeliverable({''',
'''  static String formatDeliverable({
    required String slug,
    required String title,
    required String userBrief,
    required String coreBody,
    required MarketConfig marketConfig,
    String workspaceRole = 'BOSS',
    String clientOrganization = 'Client Enterprise',
    String preparedFor = 'Executive Leadership & Stakeholders',
    DateTime? generatedAt,
  }) => formatDeliverableScored(
    slug: slug, title: title, userBrief: userBrief, coreBody: coreBody,
    marketConfig: marketConfig, workspaceRole: workspaceRole,
    clientOrganization: clientOrganization, preparedFor: preparedFor,
    generatedAt: generatedAt,
  ).text;

  static ({String text, DocumentQualityScore score}) formatDeliverableScored({''')
s = s.replace("      return coreBody;",
              "      return (text: coreBody, score: DocumentQualityScorer.evaluate(slug: slug, content: coreBody));")
s = s.replace("    return '$assembledWithoutScore\\n\\n$qualityFooter\\n';",
              "    return (text: '$assembledWithoutScore\\n\\n$qualityFooter\\n', score: score);")
p.write_text(s)

# Model fields
p = pathlib.Path('lib/features/ai_center/domain/enterprise_document.dart'); s = p.read_text()
s = s.replace("  final String? documentType;\n  OrganizationDocumentLocale localeSettings;",
              "  final String? documentType;\n  String? aiSlug;\n  int? qualityScore;\n  String? qualityGate;\n  bool? aiSourceLive;\n  OrganizationDocumentLocale localeSettings;")
s = s.replace("    this.documentType,\n    this.localeSettings",
              "    this.documentType,\n    this.aiSlug,\n    this.qualityScore,\n    this.qualityGate,\n    this.aiSourceLive,\n    this.localeSettings")
s = s.replace("    'documentType': documentType ?? category,",
              "    'documentType': documentType ?? category,\n    'aiSlug': aiSlug,\n    'qualityScore': qualityScore,\n    'qualityGate': qualityGate,\n    'aiSourceLive': aiSourceLive,")
s = s.replace("      documentType: map['documentType']?.toString(),",
              "      documentType: map['documentType']?.toString(),\n      aiSlug: map['aiSlug']?.toString(),\n      qualityScore: int.tryParse((map['qualityScore'] ?? '').toString()),\n      qualityGate: map['qualityGate']?.toString(),\n      aiSourceLive: map['aiSourceLive'] is bool ? map['aiSourceLive'] as bool : null,")
p.write_text(s)

# Repository: accept + gate blocks auto-approve
p = pathlib.Path('lib/features/ai_center/services/document_repository.dart'); s = p.read_text()
s = s.replace("    bool autoApprove = false,\n  }) {",
              "    bool autoApprove = false,\n    String? aiSlug,\n    int? qualityScore,\n    String? qualityGate,\n    bool? aiSourceLive,\n  }) {")
s = s.replace("    final canAutoApprove =\n        autoApprove && user.hasPermission(DocumentPermission.approveDocuments);",
              "    final canAutoApprove =\n        autoApprove &&\n        qualityGate != 'Draft Only' &&\n        user.hasPermission(DocumentPermission.approveDocuments);")
s = s.replace("      documentType: documentType ?? category,",
              "      documentType: documentType ?? category,\n      aiSlug: aiSlug,\n      qualityScore: qualityScore,\n      qualityGate: qualityGate,\n      aiSourceLive: aiSourceLive,")
p.write_text(s)

# Generator: scored format + pass through
p = pathlib.Path('lib/features/ai_center/presentation/widgets/generator_tab.dart'); s = p.read_text()
s = s.replace("final formattedDocument = EnterpriseDocumentFormatter.formatDeliverable(",
              "final formatted = EnterpriseDocumentFormatter.formatDeliverableScored(")
s = s.replace("contentPlainText: formattedDocument,",
              "contentPlainText: formatted.text,\n        aiSlug: tool.slug,\n        qualityScore: formatted.score.overallScore,\n        qualityGate: formatted.score.isClientReady ? 'Client Ready' : 'Draft Only',\n        aiSourceLive: generated.usedLiveGemini,")
p.write_text(s); print('phase2 ok')
