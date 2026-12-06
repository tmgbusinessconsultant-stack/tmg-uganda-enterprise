import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../connectors/device_connector_contract.dart';
import '../domain/device_intelligence_models.dart';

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
  }) async {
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
                    child: pw.Text(
                      'TMG CERTIFIED',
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
                      color: PdfColor.fromInt(0xFF0A1628),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              certificate.companyName.toUpperCase(),
                              style: pw.TextStyle(
                                color: PdfColors.white,
                                fontSize: 16,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'TMG DEVICE INTELLIGENCE - ${certificate.docType.label.toUpperCase()}',
                              style: const pw.TextStyle(
                                color: PdfColors.amber200,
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
                            color: PdfColors.green700,
                            borderRadius: pw.BorderRadius.circular(6),
                          ),
                          child: pw.Text(
                            'HEALTH SCORE: ${certificate.healthScore}/100',
                            style: pw.TextStyle(
                              color: PdfColors.white,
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
                            _kv('Certificate ID', certificate.certificateId),
                            _kv('Station ID', certificate.stationId),
                            _kv(
                              'Device Model',
                              '${scan.model} (${scan.os.label})',
                            ),
                            _kv('IMEI / Serial', scan.imeiOrSerial),
                            _kv('Operating System', scan.osVersion),
                            _kv(
                              'CPU / RAM / Storage',
                              '${scan.cpuSpec} - ${scan.ramSpec} - ${scan.storageSpec}',
                            ),
                            _kv(
                              'Battery Health',
                              '${scan.batteryHealthPercent}%',
                            ),
                            _kv(
                              'Issued At (UTC)',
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
                          pw.Text(
                            'Scan to Verify Online',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.Divider(height: 22),
                  pw.Text(
                    'HARDWARE DIAGNOSTIC MATRIX',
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
                                    ? PdfColors.green700
                                    : PdfColors.red700,
                              ),
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: pw.Text(
                              '${e.key}: ${e.value ? "PASS" : "FAIL"}',
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: e.value
                                    ? PdfColors.green900
                                    : PdfColors.red900,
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
                          pw.Text(
                            'Technician Signature: ${certificate.technicianSignature}',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                          pw.Text(
                            'Digital Signature Hash: ${certificate.digitalSignatureHash}',
                            style: const pw.TextStyle(
                              fontSize: 9,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                      pw.Text(
                        'Verify: ${certificate.qrVerificationUrl}',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.blue900,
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
            child: pw.Text(
              '$k:',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            ),
          ),
          pw.Expanded(
            child: pw.Text(v, style: const pw.TextStyle(fontSize: 10)),
          ),
        ],
      ),
    );
  }
}
