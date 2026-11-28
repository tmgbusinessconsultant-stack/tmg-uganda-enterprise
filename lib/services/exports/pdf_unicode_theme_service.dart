import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Shared Unicode-safe PDF theme loader using Noto Sans Regular/Bold/Italic.
/// Caches fonts in memory and degrades gracefully when offline or in headless tests.
class PdfUnicodeThemeService {
  static pw.ThemeData? _cachedTheme;
  static bool _attemptedLoad = false;

  static Future<pw.ThemeData?> loadTheme() async {
    if (_cachedTheme != null) return _cachedTheme;
    if (_attemptedLoad) return null;
    _attemptedLoad = true;
    try {
      final results = await Future.wait<pw.Font>([
        PdfGoogleFonts.notoSansRegular(),
        PdfGoogleFonts.notoSansBold(),
        PdfGoogleFonts.notoSansItalic(),
        PdfGoogleFonts.notoSansBoldItalic(),
      ]).timeout(const Duration(seconds: 4));

      _cachedTheme = pw.ThemeData.withFont(
        base: results[0],
        bold: results[1],
        italic: results[2],
        boldItalic: results[3],
      );
      return _cachedTheme;
    } catch (e) {
      debugPrint('PdfUnicodeThemeService offline/fallback: $e');
      return null;
    }
  }
}