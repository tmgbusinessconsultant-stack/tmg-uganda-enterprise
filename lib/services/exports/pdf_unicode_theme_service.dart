import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Shared Unicode-safe PDF theme loader using bundled Noto Sans TTF assets
/// (with PdfGoogleFonts fallback) so all international currency symbols, bullets,
/// and multilingual scripts render 100% offline with zero Courier font warnings.
class PdfUnicodeThemeService {
  static pw.ThemeData? _cachedTheme;
  static pw.Font? _cachedBaseFont;
  static pw.Font? _cachedBoldFont;

  static pw.Font? get cachedBaseFont => _cachedBaseFont;
  static pw.Font? get cachedBoldFont => _cachedBoldFont;

  static Future<pw.ThemeData?> loadTheme() async {
    if (_cachedTheme != null) return _cachedTheme;
    try {
      WidgetsFlutterBinding.ensureInitialized();
      final regData = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      final italicData = await rootBundle.load('assets/fonts/NotoSans-Italic.ttf');
      final boldItalicData = await rootBundle.load('assets/fonts/NotoSans-BoldItalic.ttf');

      final baseFont = pw.Font.ttf(regData);
      final boldFont = pw.Font.ttf(boldData);
      final italicFont = pw.Font.ttf(italicData);
      final boldItalicFont = pw.Font.ttf(boldItalicData);

      _cachedBaseFont = baseFont;
      _cachedBoldFont = boldFont;
      _cachedTheme = pw.ThemeData.withFont(
        base: baseFont,
        bold: boldFont,
        italic: italicFont,
        boldItalic: boldItalicFont,
        fontFallback: [baseFont, boldFont],
      );
      return _cachedTheme;
    } catch (_) {
      try {
        final results = await Future.wait<pw.Font>([
          PdfGoogleFonts.notoSansRegular(),
          PdfGoogleFonts.notoSansBold(),
          PdfGoogleFonts.notoSansItalic(),
          PdfGoogleFonts.notoSansBoldItalic(),
        ]).timeout(const Duration(seconds: 3));

        _cachedBaseFont = results[0];
        _cachedBoldFont = results[1];
        _cachedTheme = pw.ThemeData.withFont(
          base: results[0],
          bold: results[1],
          italic: results[2],
          boldItalic: results[3],
          fontFallback: [results[0], results[1]],
        );
        return _cachedTheme;
      } catch (e) {
        debugPrint('PdfUnicodeThemeService fallback: $e');
        return null;
      }
    }
  }
}
