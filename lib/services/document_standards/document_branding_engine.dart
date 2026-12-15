enum DocumentClassification {
  publicDoc('Public'),
  internal('Internal'),
  confidential('Confidential'),
  restricted('Restricted'),
  legalPrivileged('Legal Privileged'),
  boardConfidential('Board Confidential');

  final String label;
  const DocumentClassification(this.label);
}

class DocumentBrandingEngine {
  static const String studioName = 'TMG Enterprise AI Studio';

  static DocumentClassification resolveClassification(String slug) {
    switch (slug) {
      case 'business-contracts':
        return DocumentClassification.legalPrivileged;
      case 'business-plan':
      case 'business-assistant':
        return DocumentClassification.boardConfidential;
      case 'risk-management':
      case 'policy-risk-suite':
        return DocumentClassification.confidential;
      case 'company-policies':
      case 'sop-builder':
        return DocumentClassification.internal;
      case 'cv-builder':
      case 'cover-letter':
        return DocumentClassification.restricted;
      default:
        return DocumentClassification.confidential;
    }
  }

  static String typeCodeForSlug(String slug) {
    switch (slug) {
      case 'business-plan':
        return 'BP';
      case 'proposal-packs':
        return 'PRP';
      case 'productivity-planner':
        return 'OKR';
      case 'sop-builder':
        return 'SOP';
      case 'business-contracts':
        return 'CON';
      case 'company-policies':
        return 'POL';
      case 'risk-management':
        return 'RSK';
      case 'policy-risk-suite':
        return 'GRC';
      case 'cv-builder':
        return 'CV';
      case 'cover-letter':
        return 'CL';
      case 'document-review':
        return 'AUD';
      case 'business-assistant':
        return 'ADV';
      default:
        if (slug.startsWith('template-')) return 'TPL';
        return 'DOC';
    }
  }

  static int _deterministicFnv1a(String input) {
    var hash = 0x811c9dc5;
    for (var i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static String generateDocumentId({
    required String slug,
    required DateTime timestampUtc,
    String seedContext = '',
  }) {
    final year = timestampUtc.year.toString().padLeft(4, '0');
    final typeCode = typeCodeForSlug(slug);
    final seed = '$slug|${timestampUtc.toIso8601String()}|$seedContext';
    final seq = (_deterministicFnv1a(seed) % 900000) + 100000;
    return 'TMG-AI-$typeCode-$year-$seq';
  }

  static String buildHeader({
    required String documentId,
    required String classification,
    required String formattedDate,
    required String regionLabel,
    required String currencyCode,
  }) {
    return '''

$studioName
Document Classification: $classification
Generated: $formattedDate
Document ID: $documentId | Jurisdiction: $regionLabel | Currency: $currencyCode
================================================================================''';
  }
}
