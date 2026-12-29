import 'package:pdf/widgets.dart' as pw;

import 'pdf_unicode_theme_service.dart';

/// Centralized enterprise PDF font service guaranteeing Unicode NotoSans fonts
/// across all invoices, vouchers, QR stickers, board reports & compliance exports.
class PdfFontService {
  static pw.Font? get baseFont => PdfUnicodeThemeService.cachedBaseFont;
  static pw.Font? get boldFont => PdfUnicodeThemeService.cachedBoldFont;

  static Future<pw.ThemeData?> loadUnicodeTheme() =>
      PdfUnicodeThemeService.loadTheme();

  static Future<pw.Document> createUnicodeDocument() async {
    final theme = await loadUnicodeTheme();
    return pw.Document(theme: theme);
  }
}
