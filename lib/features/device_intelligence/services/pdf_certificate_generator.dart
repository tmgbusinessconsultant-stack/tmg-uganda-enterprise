import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

import '../../../core/localization/language_governance_engine.dart';
import '../../../core/localization/tmg_doc_labels.dart';
import '../connectors/device_connector_contract.dart';
import '../domain/device_intelligence_models.dart';

import '../../../services/exports/tmg_pdf_design.dart';

class DevicePdfCertificateGenerator {
  static pw.ThemeData? _cachedTheme;

  static Future<ByteData> _loadFontBytes(String assetPath) async {
    try {
      return await rootBundle.load(assetPath);
    } catch (_) {
      final raw = await readLocalFileBytes(assetPath);
      if (raw != null && raw.isNotEmpty) {
        return ByteData.sublistView(raw);
      }
      rethrow;
    }
  }

  static Future<pw.ThemeData> _resolveUnicodeTheme() async {
    if (_cachedTheme != null) return _cachedTheme!;
    try {
      final baseFont = pw.Font.ttf(
        await _loadFontBytes('assets/fonts/NotoSans-Regular.ttf'),
      );
      final boldFont = pw.Font.ttf(
        await _loadFontBytes('assets/fonts/NotoSans-Bold.ttf'),
      );
      final italicFont = pw.Font.ttf(
        await _loadFontBytes('assets/fonts/NotoSans-Italic.ttf'),
      );
      final boldItalicFont = pw.Font.ttf(
        await _loadFontBytes('assets/fonts/NotoSans-BoldItalic.ttf'),
      );
      final arabicFont = pw.Font.ttf(
        await _loadFontBytes('assets/fonts/NotoSansArabic-Regular.ttf'),
      );
      final arabicBoldFont = pw.Font.ttf(
        await _loadFontBytes('assets/fonts/NotoSansArabic-Bold.ttf'),
      );
      _cachedTheme = pw.ThemeData.withFont(
        base: baseFont,
        bold: boldFont,
        italic: italicFont,
        boldItalic: boldItalicFont,
        fontFallback: [arabicFont, arabicBoldFont],
      );
    } catch (_) {
      // Fonts not bundled yet - fall back to default PDF fonts so PDF still generates
      _cachedTheme = pw.ThemeData();
    }
    return _cachedTheme!;
  }

  static Future<Uint8List> buildCertificatePdf({
    required DeviceCertificateRecord certificate,
    required DiagnosticScanResult scan,
    SupportedLanguage language = SupportedLanguage.english,
  }) async {
    final L = TmgCertificateLabels.of(language);
    final theme = await _resolveUnicodeTheme();
    final doc = pw.Document(theme: theme);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) {
          return pw.Stack(
            children: [
              pw.Center(
                child: pw.Transform.rotate(
                  angle: -0.45,
                  child: pw.Opacity(
                    opacity: 0.08,
                    child: TmgText(
                      L.certified,
                      style: pw.TextStyle(
                        fontSize: 64,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.all(14),
                    decoration: const pw.BoxDecoration(
                      color: TmgPdfColors.brand,
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            TmgText(
                              certificate.companyName.toUpperCase(),
                              style: pw.TextStyle(
                                color: TmgPdfColors.onBrand,
                                fontSize: 16,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            TmgText(
                              '${L.deviceIntel} - ${certificate.docType.label.toUpperCase()}',
                              style: const pw.TextStyle(
                                color: TmgPdfColors.amber200,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: pw.BoxDecoration(
                            color: TmgPdfColors.green700,
                            borderRadius: pw.BorderRadius.circular(8),
                          ),
                          child: TmgText(
                            '${L.healthScore}: ${certificate.healthScore}/100',
                            style: pw.TextStyle(
                              color: TmgPdfColors.onBrand,
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 16),
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            _kv(L.certId, certificate.certificateId),
                            _kv(L.stationId, certificate.stationId),
                            _kv(
                              L.deviceModel,
                              '${scan.model} (${scan.os.label})',
                            ),
                            _kv(L.imei, scan.imeiOrSerial),
                            _kv(L.os, scan.osVersion),
                            _kv(
                              L.cpu,
                              '${scan.cpuSpec} - ${scan.ramSpec} - ${scan.storageSpec}',
                            ),
                            _kv(L.battery, '${scan.batteryHealthPercent}%'),
                            _kv(
                              L.issuedAt,
                              certificate.issuedAtUtc.toIso8601String(),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(width: 14),
                      pw.Column(
                        children: [
                          pw.BarcodeWidget(
                            barcode: pw.Barcode.qrCode(),
                            data: certificate.qrVerificationUrl,
                            drawText: false,
                            width: 96,
                            height: 96,
                          ),
                          pw.SizedBox(height: 4),
                          TmgText(
                            L.scanVerify,
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.Divider(height: 22),
                  TmgText(
                    L.matrix,
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: scan.hardwareChecks.entries
                        .map(
                          (e) => pw.Container(
                            width: 155,
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(
                                color: e.value
                                    ? TmgPdfColors.green700
                                    : TmgPdfColors.red700,
                              ),
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: TmgText(
                              '${e.key}: ${e.value ? L.pass : L.fail}',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: e.value
                                    ? TmgPdfColors.green900
                                    : TmgPdfColors.red900,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  pw.Spacer(),
                  pw.Divider(),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          TmgText(
                            '${L.techSig}: ${certificate.technicianSignature}',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                          TmgText(
                            '${L.digitalSig}: ${certificate.digitalSignatureHash}',
                            style: const pw.TextStyle(
                              fontSize: 9,
                              color: TmgPdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                      TmgText(
                        '${L.verify}: ${certificate.qrVerificationUrl}',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: TmgPdfColors.blue900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
    return doc.save();
  }

  static pw.Widget _kv(String k, String v) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 125,
            child: TmgText(
              '$k:',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            ),
          ),
          pw.Expanded(
            child: TmgText(v, style: const pw.TextStyle(fontSize: 10)),
          ),
        ],
      ),
    );
  }
}
