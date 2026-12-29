import 'dart:typed_data';

import '../../core/localization/language_governance_engine.dart';
import '../../core/localization/tmg_doc_labels.dart';

import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';
import 'package:printing/printing.dart';

import '../../core/config/market_config.dart';
import '../document_standards/ai_document_design_registry.dart';
import 'pdf_unicode_theme_service.dart';
import 'tmg_pdf_design.dart';

class AiDocumentPdfService {
  static String _clean(String raw) => raw
      .replaceAll('**', '')
      .replaceAll('__', '')
      .replaceAll(RegExp(r'`'), '')
      .trim();

  static bool _isTableRow(String l) =>
      l.trim().startsWith('|') && l.trim().endsWith('|');
  static bool _isTableSep(String l) =>
      _isTableRow(l) && RegExp(r'^[\|\-\:\s]+$').hasMatch(l.trim());
  static List<String> _cells(String l) => l
      .trim()
      .substring(1, l.trim().length - 1)
      .split('|')
      .map(_clean)
      .toList();

  static List<pw.Widget> _renderBody(String content) {
    final lines = content.split('\n');
    final out = <pw.Widget>[];
    var i = 0;
    while (i < lines.length) {
      final line = lines[i].trim();
      if (line.isEmpty || RegExp(r'^[=\-]{3,}$').hasMatch(line)) {
        out.add(pw.SizedBox(height: 6));
        i++;
        continue;
      }
      if (_isTableRow(line)) {
        final rows = <List<String>>[];
        while (i < lines.length && _isTableRow(lines[i])) {
          if (!_isTableSep(lines[i])) rows.add(_cells(lines[i]));
          i++;
        }
        if (rows.isNotEmpty) {
          out.add(
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 6),
              child: pw.TableHelper.fromTextArray(
                headers: rows.first.map(TmgPdfShaper.shape).toList(),
                data: rows
                    .skip(1)
                    .map((r) => r.map(TmgPdfShaper.shape).toList())
                    .toList(),
                headerStyle: TmgPdfText.tableHeader,
                headerDecoration: const pw.BoxDecoration(
                  color: TmgPdfColors.brand,
                ),
                cellStyle: TmgPdfText.body,
                cellPadding: const pw.EdgeInsets.all(5),
                border: pw.TableBorder.all(
                  color: TmgPdfColors.border,
                  width: 0.5,
                ),
                oddRowDecoration: const pw.BoxDecoration(
                  color: TmgPdfColors.background,
                ),
              ),
            ),
          );
        }
        continue;
      }
      if (line.startsWith('#')) {
        final level = RegExp(r'^#+').firstMatch(line)!.group(0)!.length;
        out.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
            child: TmgText(
              _clean(line.replaceAll(RegExp(r'^#+\s*'), '')),
              style: level <= 1 ? TmgPdfText.title : TmgPdfText.heading,
            ),
          ),
        );
      } else if (RegExp('^([-\\*\\u2022]|\\d+[\\.\\)])\\s+').hasMatch(line)) {
        out.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 14, bottom: 3),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                TmgText('\u2022  ', style: TmgPdfText.body),
                pw.Expanded(
                  child: TmgText(
                    _clean(
                      line.replaceAll(
                        RegExp('^([-\\*\\u2022]|\\d+[\\.\\)])\\s+'),
                        '',
                      ),
                    ),
                    style: TmgPdfText.body,
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        out.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: TmgText(
              _clean(line),
              style: TmgPdfText.body.copyWith(lineSpacing: 1.35),
            ),
          ),
        );
      }
      i++;
    }
    return out;
  }

  static pw.Widget _signBlock(String label, String dateLabel) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 28),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(height: 0.8, color: TmgPdfColors.textSecondary),
              pw.SizedBox(height: 4),
              TmgText(label, style: TmgPdfText.muted),
            ],
          ),
        ),
        pw.SizedBox(width: 32),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(height: 0.8, color: TmgPdfColors.textSecondary),
              pw.SizedBox(height: 4),
              TmgText(dateLabel, style: TmgPdfText.muted),
            ],
          ),
        ),
      ],
    ),
  );

  static Future<Uint8List> buildDocumentPdfBytes({
    required String toolTitle,
    required String content,
    required MarketConfig marketConfig,
    String slug = 'generic',
    bool isRtl = false,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final L = TmgGenericDocLabels.of(language);
    final D = TmgDocLabels.of(language);
    final rtl = isRtl || language == SupportedLanguage.arabic;
    final design = AiDocumentDesignRegistry.bySlug(slug);
    final pdfTheme = await PdfUnicodeThemeService.loadTheme();
    final pdf = pw.Document(theme: pdfTheme);
    final dateStr = DateFormat('dd MMM yyyy').format(DateTime.now());
    final people = design.family == AiDocFamily.people;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: TmgPdfPaper.a4.format,
        margin: TmgPdfPaper.a4.margin,
        header: people
            ? null
            : (ctx) => pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 8),
                margin: const pw.EdgeInsets.only(bottom: 12),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(
                      color: TmgPdfColors.executiveGold,
                      width: 1.5,
                    ),
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        TmgText(
                          L.consulting,
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                            color: TmgPdfColors.brand,
                          ),
                        ),
                        TmgText(
                          '${L.strategic} (${marketConfig.hqLocationLabel})',
                          style: TmgPdfText.small,
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        TmgText(
                          TmgGenericDocLabels.classification(
                            design.classification.label,
                            language,
                          ).toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: TmgPdfColors.negative,
                          ),
                        ),
                        TmgText(dateStr, style: TmgPdfText.small),
                      ],
                    ),
                  ],
                ),
              ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: TmgPdfColors.border, width: 0.8),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              TmgText(
                people ? '' : '${L.aiSuite} (${marketConfig.currencyCode})',
                style: TmgPdfText.small,
              ),
              TmgText(
                '${L.page} ${ctx.pageNumber} ${L.ofWord} ${ctx.pagesCount}',
                style: TmgPdfText.small,
              ),
            ],
          ),
        ),
        build: (ctx) => [
          tmgPdfDirection(
            isRtl: rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                TmgText(toolTitle.toUpperCase(), style: TmgPdfText.title),
                pw.SizedBox(height: 10),
                ..._renderBody(content),
                if (design.approvalBlock) _signBlock(L.approved, D.date),
                if (design.signatureBlock) _signBlock(L.signed, D.date),
              ],
            ),
          ),
        ],
      ),
    );
    return pdf.save();
  }

  static Future<void> shareOrDownloadPdf({
    required String slug,
    required String toolTitle,
    required String content,
    required MarketConfig marketConfig,
    bool isRtl = false,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final bytes = await buildDocumentPdfBytes(
      toolTitle: toolTitle,
      content: content,
      marketConfig: marketConfig,
      slug: slug,
      isRtl: isRtl,
      language: language,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'TMG_${slug}_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }
}
