import 'dart:typed_data';

import '../../../../core/config/market_config.dart';
import '../../../../services/exports/ai_document_pdf_service.dart';
import '../../domain/models/marketing_models.dart';

class MarketingExportService {
  static String formatCampaignBrief({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
  }) {
    final approvalLine = campaign.approvedByUid != null
        ? '${campaign.status.name.toUpperCase()} (Approved by ${campaign.approvedByUid})'
        : '${campaign.status.name.toUpperCase()} (Pending Human Approval)';
    final buf = StringBuffer()
      ..writeln('CAMPAIGN BRIEF: ${campaign.title}')
      ..writeln(
        'Brand: ${brand.businessName} | Platform: ${campaign.platform} | Language: ${campaign.language.toUpperCase()} | Duration: ${campaign.durationSeconds}s',
      )
      ..writeln('Approval Status: $approvalLine')
      ..writeln('')
      ..writeln('1. HEADLINE')
      ..writeln(campaign.headline)
      ..writeln('')
      ..writeln('2. SOCIAL MEDIA CAPTION')
      ..writeln(campaign.caption)
      ..writeln('')
      ..writeln('3. WHATSAPP PROMOTIONAL MESSAGE')
      ..writeln(campaign.whatsappMessage)
      ..writeln('')
      ..writeln('4. CALL TO ACTION')
      ..writeln(campaign.callToAction)
      ..writeln('')
      ..writeln('5. VIDEO STORYBOARD & PRODUCTION PROMPTS');
    for (int i = 0; i < campaign.scenes.length; i++) {
      final s = campaign.scenes[i];
      buf
        ..writeln('Scene ${i + 1} (${s.startSeconds}s - ${s.endSeconds}s)')
        ..writeln('  Visual Direction: ${s.visualDirection}')
        ..writeln('  Voiceover: ${s.voiceover}')
        ..writeln('  On-Screen Text: ${s.onScreenText}');
      if (s.imagePrompt.trim().isNotEmpty) {
        buf.writeln('  AI Visual Prompt: ${s.imagePrompt}');
      }
    }
    if (campaign.qualityReport != null) {
      final q = campaign.qualityReport!;
      buf
        ..writeln('')
        ..writeln('6. QUALITY ASSURANCE REPORT (Score: ${q.qualityScore}/100)')
        ..writeln(
          'Deterministic Checks: ${q.passedDeterministicChecks ? 'PASSED' : 'NEEDS REVIEW'}',
        );
      for (final err in q.blockingErrors) {
        buf.writeln('  [BLOCKING] $err');
      }
      for (final warn in q.editorialWarnings) {
        buf.writeln('  [WARNING] $warn');
      }
    }
    return buf.toString().trim();
  }

  static Future<Uint8List> buildCampaignPdfBytes({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    required MarketConfig marketConfig,
  }) {
    final content = formatCampaignBrief(campaign: campaign, brand: brand);
    return AiDocumentPdfService.buildDocumentPdfBytes(
      toolTitle: 'Marketing Campaign Brief - ${campaign.title}',
      content: content,
      marketConfig: marketConfig,
    );
  }
}
