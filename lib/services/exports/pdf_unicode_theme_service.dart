import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfUnicodeThemeService {
  static pw.ThemeData? _cachedTheme;
  static pw.Font? _cachedBaseFont;
  static pw.Font? _cachedBoldFont;
  static pw.Font? _cachedArabicBaseFont;
  static pw.Font? _cachedArabicBoldFont;
  static pw.Font? get cachedBaseFont => _cachedBaseFont;
  static pw.Font? get cachedBoldFont => _cachedBoldFont;
  static pw.Font? get cachedArabicBaseFont => _cachedArabicBaseFont;
  static pw.Font? get cachedArabicBoldFont => _cachedArabicBoldFont;
  static Future<pw.ThemeData?> loadTheme() async {
    if (_cachedTheme != null) return _cachedTheme;
    try {
      WidgetsFlutterBinding.ensureInitialized();
      final regData = await rootBundle.load(
        'assets/fonts/NotoSans-Regular.ttf',
      );
      final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      final italicData = await rootBundle.load(
        'assets/fonts/NotoSans-Italic.ttf',
      );
      final boldItalicData = await rootBundle.load(
        'assets/fonts/NotoSans-BoldItalic.ttf',
      );
      final baseFont = pw.Font.ttf(regData);
      final boldFont = pw.Font.ttf(boldData);
      final italicFont = pw.Font.ttf(italicData);
      final boldItalicFont = pw.Font.ttf(boldItalicData);
      final fallbacks = <pw.Font>[baseFont, boldFont];
      try {
        final arRegData = await rootBundle.load(
          'assets/fonts/NotoSansArabic-Regular.ttf',
        );
        final arBoldData = await rootBundle.load(
          'assets/fonts/NotoSansArabic-Bold.ttf',
        );
        _cachedArabicBaseFont = pw.Font.ttf(arRegData);
        _cachedArabicBoldFont = pw.Font.ttf(arBoldData);
        fallbacks.addAll([_cachedArabicBaseFont!, _cachedArabicBoldFont!]);
      } catch (e) {
        debugPrint('NotoSansArabic asset load note: $e');
      }
      _cachedBaseFont = baseFont;
      _cachedBoldFont = boldFont;
      _cachedTheme = pw.ThemeData.withFont(
        base: baseFont,
        bold: boldFont,
        italic: italicFont,
        boldItalic: boldItalicFont,
        fontFallback: fallbacks,
      );
      return _cachedTheme;
    } catch (_) {
      try {
        final results = await Future.wait<pw.Font>([
          PdfGoogleFonts.notoSansRegular(),
          PdfGoogleFonts.notoSansBold(),
          PdfGoogleFonts.notoSansItalic(),
          PdfGoogleFonts.notoSansBoldItalic(),
          PdfGoogleFonts.notoSansArabicRegular(),
          PdfGoogleFonts.notoSansArabicBold(),
        ]).timeout(const Duration(seconds: 3));
        _cachedBaseFont = results[0];
        _cachedBoldFont = results[1];
        _cachedArabicBaseFont = results[4];
        _cachedArabicBoldFont = results[5];
        _cachedTheme = pw.ThemeData.withFont(
          base: results[0],
          bold: results[1],
          italic: results[2],
          boldItalic: results[3],
          fontFallback: [results[0], results[1], results[4], results[5]],
        );
        return _cachedTheme;
      } catch (e) {
        debugPrint('PdfUnicodeThemeService fallback: $e');
        return null;
      }
    }
  }
}
