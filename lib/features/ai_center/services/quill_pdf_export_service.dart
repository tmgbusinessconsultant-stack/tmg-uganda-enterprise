import 'dart:convert';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../domain/enterprise_document.dart';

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
        .replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E]'), '');
  }

  static Future<Uint8List> buildPdfFromDelta({
    required EnterpriseDocument document,
    required String deltaJson,
    required String organizationName,
  }) async {
    final pdf = pw.Document();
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
      final pw.FontWeight weight = headerLevel != null ? pw.FontWeight.bold : pw.FontWeight.normal;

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
              style: pw.TextStyle(fontSize: fontSize, fontWeight: weight, color: PdfColors.grey900, lineSpacing: 2.5),
              children: [
                if (prefix.isNotEmpty)
                  pw.TextSpan(text: prefix, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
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
              text: seg,
              style: pw.TextStyle(
                fontWeight: attrs?['bold'] == true ? pw.FontWeight.bold : pw.FontWeight.normal,
                fontStyle: attrs?['italic'] == true ? pw.FontStyle.italic : pw.FontStyle.normal,
                decoration: attrs?['underline'] == true ? pw.TextDecoration.underline : pw.TextDecoration.none,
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

    final exportedUtc = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now().toUtc());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          margin: const pw.EdgeInsets.only(bottom: 12),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.8)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _pdfSafe(document.title),
                      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900),
                    ),
                    pw.Text(
                      _pdfSafe('${organizationName.toUpperCase()} | ${document.category} | ${document.version} | ${document.classification.label}'),
                      style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ),
              pw.Text(
                'Status: ${document.documentStatus.label}',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.green800),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                _pdfSafe('Currency: ${document.localeSettings.currencyCode} | Exported: $exportedUtc UTC'),
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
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
  }) async {
    final bytes = await buildPdfFromDelta(
      document: document,
      deltaJson: deltaJson,
      organizationName: organizationName,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${document.id}_${document.version}.pdf',
    );
  }
}