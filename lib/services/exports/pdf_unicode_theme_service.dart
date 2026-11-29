import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Shared Unicode-safe PDF theme loader using bundled Noto Sans TTF assets
/// (with PdfGoogleFonts fallback) so all international currency symbols, bullets,
/// and Courier fallbacks render 100% offline with zero font warnings.
class PdfUnicodeThemeService {
  static pw.ThemeData? _cachedTheme;
  static bool _attemptedLoad = false;

  static Future<pw.ThemeData?> loadTheme() async {
    if (_cachedTheme != null) return _cachedTheme;
    if (_attemptedLoad) return null;
    _attemptedLoad = true;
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

      _cachedTheme = pw.ThemeData.withFont(
        base: baseFont,
        bold: boldFont,
        italic: italicFont,
        boldItalic: boldItalicFont,
        fontFallback: [baseFont],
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

        _cachedTheme = pw.ThemeData.withFont(
          base: results[0],
          bold: results[1],
          italic: results[2],
          boldItalic: results[3],
          fontFallback: [results[0]],
        );
        return _cachedTheme;
      } catch (e) {
        debugPrint('PdfUnicodeThemeService fallback: $e');
        return null;
      }
    }
  }
}
