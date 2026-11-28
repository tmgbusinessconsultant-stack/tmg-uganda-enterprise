import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Shared Unicode-safe PDF theme loader using bundled Noto Sans TTF assets
/// (with PdfGoogleFonts fallback) so all international currency symbols & bullets
/// render 100% offline with zero Helvetica Unicode warnings.
class PdfUnicodeThemeService {
  static pw.ThemeData? _cachedTheme;
  static bool _attemptedLoad = false;

  static Future<pw.ThemeData?> loadTheme() async {
    if (_cachedTheme != null) return _cachedTheme;
    if (_attemptedLoad) return null;
    _attemptedLoad = true;
    try {
      final regData = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      final italicData = await rootBundle.load('assets/fonts/NotoSans-Italic.ttf');
      final boldItalicData = await rootBundle.load('assets/fonts/NotoSans-BoldItalic.ttf');

      _cachedTheme = pw.ThemeData.withFont(
        base: pw.Font.ttf(regData),
        bold: pw.Font.ttf(boldData),
        italic: pw.Font.ttf(italicData),
        boldItalic: pw.Font.ttf(boldItalicData),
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
        );
        return _cachedTheme;
      } catch (e) {
        debugPrint('PdfUnicodeThemeService fallback: $e');
        return null;
      }
    }
  }
}