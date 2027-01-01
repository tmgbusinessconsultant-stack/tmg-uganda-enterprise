// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/exports/pdf_unicode_theme_service.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:tmg_app/services/exports/tmg_pdf_text.dart';

void main() {
  test('arabic shaping proof', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final theme = await PdfUnicodeThemeService.loadTheme();
    final ar = PdfUnicodeThemeService.cachedArabicBaseFont;
    // as-salamu alaykum
    final salam = String.fromCharCodes([
      0x627,
      0x644,
      0x633,
      0x644,
      0x627,
      0x645,
      0x20,
      0x639,
      0x644,
      0x64A,
      0x643,
      0x645,
    ]);
    final shaped = TmgPdfShaper.shape(salam);
    print('shaped=${shaped.codeUnits}');
    expect(shaped.runes.any((r) => r >= 0xFE80 && r <= 0xFEFC), isTrue);
    expect(TmgPdfShaper.shape('Total 1,250'), 'Total 1,250');
    final pdf = pw.Document(theme: theme);
    pdf.addPage(
      pw.Page(
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Explicit Arabic font:',
              style: const pw.TextStyle(fontSize: 16),
            ),
            pw.Text(
              TmgPdfShaper.shape(salam),
              style: pw.TextStyle(fontSize: 28, font: ar),
            ),
            pw.SizedBox(height: 16),
            pw.Text('Fallback only:', style: const pw.TextStyle(fontSize: 16)),
            pw.Text(
              TmgPdfShaper.shape('Total 1,250 QAR $salam 2026'),
              style: const pw.TextStyle(fontSize: 28),
            ),
          ],
        ),
      ),
    );
    await File('build/arabic_test.pdf').writeAsBytes(await pdf.save());
  });
}
