import '../../platform_v2/domain/platform_v2_models.dart';
import '../../../core/localization/language_governance_engine.dart';
import '../../../core/localization/tmg_doc_labels.dart';
import '../../platform_v2/services/tmg_platform_v2_service.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import '../../../services/exports/pdf_unicode_theme_service.dart';

import 'package:printing/printing.dart';

import '../domain/enterprise_document.dart';
import '../../../services/exports/tmg_pdf_design.dart';

class QuillPdfExportService {
  static String _pdfSafe(String raw) {
    return raw
        .replaceAll('\u2022', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2019', "'")
        .replaceAll('\u2018', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll(
          RegExp(
            r'[^\x09\x0A\x0D\x20-\x7E\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]',
          ),
          '',
        );
  }

  static String resolveEffectiveWatermark({
    String? customWatermarkOverride,
    SupportedLanguage language = SupportedLanguage.english,
  }) {
    final svc = TmgPlatformV2Service.instance;
    if (!svc.featureFlags.watermarkEnabled) return '';
    final plan = svc.activePlan;
    if (plan.watermarkMode == WatermarkPolicyMode.forced) {
      return plan.defaultWatermarkText.isNotEmpty
          ? plan.defaultWatermarkText
          : TmgGenericDocLabels.of(language).generatedFree;
    }
    if (customWatermarkOverride != null &&
        customWatermarkOverride.trim().isNotEmpty) {
      return customWatermarkOverride.trim();
    }
    if (plan.watermarkMode == WatermarkPolicyMode.custom) {
      return plan.defaultWatermarkText;
    }
    return '';
  }

  static Future<Uint8List> buildPdfFromDelta({
    required EnterpriseDocument document,
    required String deltaJson,
    required String organizationName,
    String? customWatermarkOverride,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final isDraftOnly = document.qualityGate == 'Draft Only';
    final effectiveWatermark = isDraftOnly
        ? TmgGenericDocLabels.of(language).draft
        : resolveEffectiveWatermark(
            customWatermarkOverride: customWatermarkOverride,
            language: language,
          );
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);
    final widgets = <pw.Widget>[];

    List<dynamic> ops = const [];
    try {
      final decoded = jsonDecode(deltaJson);
      if (decoded is List) {
        ops = decoded;
      } else if (decoded is Map && decoded['ops'] is List) {
        ops = decoded['ops'] as List<dynamic>;
      }
    } on Exception {
      ops = [
        {'insert': '${document.contentPlainText}\n'},
      ];
    }

    final currentLineSpans = <pw.TextSpan>[];
    int bulletCounter = 0;

    void flushLine(Map<String, dynamic>? blockAttrs) {
      final headerLevel = blockAttrs?['header'];
      final listType = blockAttrs?['list']?.toString();

      if (currentLineSpans.isEmpty) {
        widgets.add(pw.SizedBox(height: 6));
        return;
      }

      final double fontSize = headerLevel == 1
          ? 16
          : headerLevel == 2
          ? 13.5
          : headerLevel == 3
          ? 12
          : 10.5;
      final pw.FontWeight weight = headerLevel != null
          ? pw.FontWeight.bold
          : pw.FontWeight.normal;

      String prefix = '';
      if (listType == 'bullet') {
        prefix = '- ';
        bulletCounter = 0;
      } else if (listType == 'ordered') {
        bulletCounter += 1;
        prefix = '$bulletCounter. ';
      } else if (listType == 'checked') {
        prefix = '[x] ';
        bulletCounter = 0;
      } else if (listType == 'unchecked') {
        prefix = '[ ] ';
        bulletCounter = 0;
      } else {
        bulletCounter = 0;
      }

      widgets.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(
            top: headerLevel != null ? 8 : 2,
            bottom: headerLevel != null ? 4 : 3,
            left: listType != null ? 14 : 0,
          ),
          child: pw.RichText(
            text: pw.TextSpan(
              style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: weight,
                color: TmgPdfColors.grey900,
                lineSpacing: 2.5,
              ),
              children: [
                if (prefix.isNotEmpty)
                  pw.TextSpan(
                    text: TmgPdfShaper.shape(prefix),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ...List<pw.TextSpan>.from(currentLineSpans),
              ],
            ),
          ),
        ),
      );
      currentLineSpans.clear();
    }

    for (final rawOp in ops) {
      if (rawOp is! Map) continue;
      final insertVal = rawOp['insert'];
      if (insertVal is! String) continue;
      final attrs = rawOp['attributes'] is Map
          ? Map<String, dynamic>.from(rawOp['attributes'] as Map)
          : null;

      final segments = insertVal.split('\n');
      for (int i = 0; i < segments.length; i++) {
        final seg = _pdfSafe(segments[i]);
        if (seg.isNotEmpty) {
          currentLineSpans.add(
            pw.TextSpan(
              text: TmgPdfShaper.shape(seg),
              style: pw.TextStyle(
                fontWeight: attrs?['bold'] == true
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
                fontStyle: attrs?['italic'] == true
                    ? pw.FontStyle.italic
                    : pw.FontStyle.normal,
                decoration: attrs?['underline'] == true
                    ? pw.TextDecoration.underline
                    : pw.TextDecoration.none,
              ),
            ),
          );
        }
        if (i < segments.length - 1) {
          flushLine(attrs);
        }
      }
    }
    if (currentLineSpans.isNotEmpty) {
      flushLine(null);
    }

    final exportedUtc = DateFormat('yyyy-MM-dd HH:mm')
        .format(DateTime.now().toUtc());

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(36),
          buildBackground: effectiveWatermark.isEmpty
              ? null
              : (ctx) => pw.Center(
                  child: pw.Transform.rotateBox(
                    angle: -0.45,
                    child: pw.Opacity(
                      opacity: 0.14,
                      child: TmgText(
                        _pdfSafe(effectiveWatermark),
                        style: pw.TextStyle(
                          fontSize: 34,
                          fontWeight: pw.FontWeight.bold,
                          color: TmgPdfColors.grey600,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          margin: const pw.EdgeInsets.only(bottom: 12),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: TmgPdfColors.grey400, width: 0.8),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    TmgText(
                      _pdfSafe(document.title),
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: TmgPdfColors.blue900,
                      ),
                    ),
                    TmgText(
                      _pdfSafe(
                        '${organizationName.toUpperCase()} | ${document.category} | ${document.version} | ${TmgGenericDocLabels.classification(document.classification.label, language)}',
                      ),
                      style: const pw.TextStyle(
                        fontSize: 11,
                        color: TmgPdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ),
              TmgText(
                'Status: ${document.documentStatus.label}${document.qualityGate == null ? '' : ' | ${document.qualityGate} ${document.qualityScore ?? ''}/100'}',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: TmgPdfColors.green800,
                ),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: TmgPdfColors.grey300, width: 0.6),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              TmgText(
                _pdfSafe(
                  '${document.aiSlug ?? document.category} | Currency: ${document.localeSettings.currencyCode} | Exported: $exportedUtc UTC',
                ),
                style: const pw.TextStyle(
                  fontSize: 11,
                  color: TmgPdfColors.grey600,
                ),
              ),
              TmgText(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 11,
                  color: TmgPdfColors.grey600,
                ),
              ),
            ],
          ),
        ),
        build: (ctx) => widgets,
      ),
    );

    return pdf.save();
  }

  static Future<void> shareOrDownloadPdf({
    required EnterpriseDocument document,
    required String deltaJson,
    required String organizationName,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final bytes = await buildPdfFromDelta(
      document: document,
      deltaJson: deltaJson,
      organizationName: organizationName,
      language: language,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${document.id}_${document.version}.pdf',
    );
  }
}
