import 'dart:convert';

import '../../../../core/localization/language_governance_engine.dart';

import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import '../../../../core/config/market_config.dart';
import '../../../../services/exports/ai_document_pdf_service.dart';
import '../../domain/models/marketing_creative_asset.dart';
import '../../domain/models/marketing_models.dart';
import 'marketing_image_generation_service.dart';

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
    SupportedLanguage language = SupportedLanguage.english,
  }) {
    final content = formatCampaignBrief(campaign: campaign, brand: brand);
    return AiDocumentPdfService.buildDocumentPdfBytes(
      toolTitle: 'Marketing Campaign Brief - ${campaign.title}',
      content: content,
      marketConfig: marketConfig,
      language: language,
    );
  }

  /// Structured JSON exchange payload with approval & content-hash metadata.
  static String buildCampaignJson({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
  }) {
    final payload = {
      'schemaVersion': '1.0',
      'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'approvalVerified': campaign.hasValidApproval,
      'contentSha256': campaign.computeContentHash(),
      'brand': brand.toMap(),
      'campaign': campaign.toMap(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Complete campaign delivery ZIP containing PDF brief, JSON, PNG graphic, JPEG graphic & SHA256SUMS.txt.
  static Future<Uint8List> buildCampaignDeliveryZip({
    required MarketingCampaign campaign,
    required MarketingBrandProfile brand,
    required MarketConfig marketConfig,
    bool previewScaleGraphics = false,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    if (campaign.businessId.trim() != brand.businessId.trim()) {
      throw StateError(
        'Tenant mismatch between campaign and brand profile during ZIP export.',
      );
    }

    final pdfBytes = await buildCampaignPdfBytes(
      campaign: campaign,
      brand: brand,
      marketConfig: marketConfig,
      language: language,
    );
    final jsonBytes = Uint8List.fromList(
      utf8.encode(buildCampaignJson(campaign: campaign, brand: brand)),
    );
    final pngAsset = MarketingImageGenerationService.renderCampaignGraphic(
      campaign: campaign,
      brand: brand,
      aspectRatio: MarketingCreativeAspectRatio.square1x1,
      format: MarketingCreativeFormat.png,
      previewScale: previewScaleGraphics,
    );
    final jpgAsset = MarketingImageGenerationService.renderCampaignGraphic(
      campaign: campaign,
      brand: brand,
      aspectRatio: MarketingCreativeAspectRatio.square1x1,
      format: MarketingCreativeFormat.jpeg,
      previewScale: previewScaleGraphics,
    );

    final files = <String, Uint8List>{
      'campaign_brief.pdf': pdfBytes,
      'campaign.json': jsonBytes,
      'creative_square_1x1.png': pngAsset.bytes,
      'creative_square_1x1.jpg': jpgAsset.bytes,
    };

    final sumsBuf = StringBuffer();
    final archive = Archive();
    for (final entry in files.entries) {
      final digest = sha256.convert(entry.value).toString();
      sumsBuf.writeln('$digest *${entry.key}');
      archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
    }

    final sumsBytes = Uint8List.fromList(utf8.encode(sumsBuf.toString()));
    archive.addFile(ArchiveFile('SHA256SUMS.txt', sumsBytes.length, sumsBytes));

    final encodedZip = ZipEncoder().encode(archive);
    if (encodedZip == null) {
      throw StateError('Failed to encode campaign delivery ZIP package.');
    }
    return Uint8List.fromList(encodedZip);
  }
}
