import pathlib
p = pathlib.Path('lib/services/document_standards/ai_document_design_registry.dart'); s = p.read_text()
s = s.replace('  final List<String> requiredSections;',
'''  final List<String> requiredSections;
  final List<String> criticalSections; // missing = critical defect
  final bool requiresTable;
  int get minClientReadyScore => switch (family) {
        AiDocFamily.legal || AiDocFamily.governance => 90,
        AiDocFamily.board || AiDocFamily.commercial || AiDocFamily.audit => 85,
        AiDocFamily.operations => 80,
        AiDocFamily.people => 75,
      };''')
s = s.replace('    this.approvalBlock = false,',
              '    this.approvalBlock = false,\n    this.criticalSections = const [],\n    this.requiresTable = false,')
# scenario specifics
s = s.replace("slug: 'business-contracts', family: AiDocFamily.legal, signatureBlock: true,",
              "slug: 'business-contracts', family: AiDocFamily.legal, signatureBlock: true, criticalSections: ['parties','payment','termination','governing law','qualified legal counsel'],")
s = s.replace("slug: 'business-plan', family: AiDocFamily.board, approvalBlock: true,",
              "slug: 'business-plan', family: AiDocFamily.board, approvalBlock: true, requiresTable: true, criticalSections: ['revenue model','capital requirements','break-even'],")
s = s.replace("slug: 'proposal-packs', family: AiDocFamily.commercial, signatureBlock: true,",
              "slug: 'proposal-packs', family: AiDocFamily.commercial, signatureBlock: true, requiresTable: true, criticalSections: ['scope','deliverables','timeline','acceptance'],")
s = s.replace("slug: 'risk-management', family: AiDocFamily.governance, approvalBlock: true,",
              "slug: 'risk-management', family: AiDocFamily.governance, approvalBlock: true, requiresTable: true, criticalSections: ['risk rating','risk owner','residual risk'],")
s = s.replace("slug: 'sop-builder', family: AiDocFamily.operations, approvalBlock: true,",
              "slug: 'sop-builder', family: AiDocFamily.operations, approvalBlock: true, criticalSections: ['purpose','procedure','audit'],")
s = s.replace("slug: 'document-review', family: AiDocFamily.audit,",
              "slug: 'document-review', family: AiDocFamily.audit, requiresTable: true, criticalSections: ['findings','severity','evidence'],")
p.write_text(s); print('registry ok')
