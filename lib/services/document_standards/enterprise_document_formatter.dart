import '../../core/config/market_config.dart';
import 'document_branding_engine.dart';
import 'document_cover_page_builder.dart';
import 'document_quality_scorer.dart';
import 'document_release_gate.dart';
import 'document_versioning_engine.dart';
import 'executive_summary_builder.dart';

class EnterpriseDocumentFormatter {
  static String formatDeliverable({
    required String slug,
    required String title,
    required String userBrief,
    required String coreBody,
    required MarketConfig marketConfig,
    String workspaceRole = 'BOSS',
    String clientOrganization = 'Client Enterprise',
    String preparedFor = 'Executive Leadership & Stakeholders',
    DateTime? generatedAt,
  }) {
    if (coreBody.contains(DocumentBrandingEngine.studioName) &&
        coreBody.contains('TMG AI QUALITY SCORE')) {
      return coreBody;
    }
    final now = (generatedAt ?? DateTime.now()).toUtc();
    final formattedDate = DocumentVersioningEngine.formatDate(now);
    final classificationEnum = DocumentBrandingEngine.resolveClassification(slug);
    final classification = classificationEnum.label;
    final documentId = DocumentBrandingEngine.generateDocumentId(
      slug: slug,
      timestampUtc: now,
      seedContext: '$clientOrganization|$userBrief',
    );
    final ownerRole = _resolveOwnerLabel(workspaceRole);
    final header = DocumentBrandingEngine.buildHeader(
      documentId: documentId,
      classification: classification,
      formattedDate: formattedDate,
      regionLabel: marketConfig.regionLabel,
      currencyCode: marketConfig.currencyCode,
    );
    final coverPage = DocumentCoverPageBuilder.buildCoverPage(
      title: title,
      clientOrganization: clientOrganization.trim().isEmpty
          ? 'Client Enterprise'
          : clientOrganization.trim(),
      preparedFor: preparedFor.trim().isEmpty
          ? 'Executive Leadership & Stakeholders'
          : preparedFor.trim(),
      classification: classification,
      documentId: documentId,
      formattedDate: formattedDate,
    );
    final snapshot = ExecutiveSummaryBuilder.buildExecutiveSnapshot(
      slug: slug,
      brief: userBrief,
      ownerRole: ownerRole,
      currencyCode: marketConfig.currencyCode,
    );
    var normalizedBody = sanitizeText(coreBody);
    if (slug == 'business-contracts' &&
        !normalizedBody.toLowerCase().contains('qualified legal counsel')) {
      normalizedBody = '$normalizedBody\n\n'
          'IMPORTANT:\n'
          'This document is an AI-generated business draft.\n'
          'It must be reviewed by qualified legal counsel before execution.';
    }
    final initialVersionControl =
        DocumentVersioningEngine.buildVersionControlBlock(
      documentId: documentId,
      ownerRole: ownerRole,
      generatedAt: now,
      version: '1.0',
      revision: 0,
      status: 'Draft',
      approvalStatus: 'Pending',
    );
    final preliminaryAssembly = [
      header,
      coverPage,
      snapshot,
      normalizedBody,
      initialVersionControl,
    ].join('\n\n');
    final score = DocumentQualityScorer.evaluate(
      slug: slug,
      content: preliminaryAssembly,
    );
    final finalStatus = DocumentReleaseGate.evaluate(score).label;
    final finalVersionControl =
        DocumentVersioningEngine.buildVersionControlBlock(
      documentId: documentId,
      ownerRole: ownerRole,
      generatedAt: now,
      version: '1.0',
      revision: 0,
      status: finalStatus,
      approvalStatus: 'Pending',
    );
    final assembledWithoutScore = [
      header,
      coverPage,
      snapshot,
      normalizedBody,
      finalVersionControl,
    ].join('\n\n');
    final qualityFooter = DocumentQualityScorer.formatQualityFooter(score);
    return '$assembledWithoutScore\n\n$qualityFooter\n';
  }

  static String sanitizeText(String text) {
    return text.replaceAll(DocumentQualityScorer.emojiPattern, '').trim();
  }

  static String _resolveOwnerLabel(String role) {
    switch (role.trim().toUpperCase()) {
      case 'BOSS':
      case 'OWNER':
        return 'Managing Director / Business Owner';
      case 'SUPERVISOR':
        return 'Operations & Branch Supervisor';
      case 'ADMIN':
        return 'TMG Platform Governance Lead';
      default:
        return 'Authorized Enterprise Lead';
    }
  }
}
