import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// PDF mirror of TmgColors (app_theme.dart). Same hex, PdfColor type.
/// UI uses TmgColors, PDF uses TmgPdfColors. Never PdfColors.* in app code.
class TmgPdfColors {
  static const brand = PdfColor(0.0588, 0.1608, 0.2588); // 0xFF0F2942
  static const deepNavy = PdfColor(0.0745, 0.1333, 0.2196); // 0xFF132238
  static const executiveGold = PdfColor(0.9569, 0.7059, 0.0000); // 0xFFF4B400
  static const warning = PdfColor(0.8510, 0.4667, 0.0235); // 0xFFD97706
  static const positive = PdfColor(0.0588, 0.5412, 0.3725); // 0xFF0F8A5F
  static const statusGreen = PdfColor(0.0863, 0.6392, 0.2902); // 0xFF16A34A
  static const negative = PdfColor(0.8627, 0.1490, 0.1490); // 0xFFDC2626
  static const info = PdfColor(0.0588, 0.3843, 0.9961); // 0xFF0F62FE
  static const surface = PdfColors.white;
  static const onBrand = PdfColors.white;
  static const background = PdfColor(0.9725, 0.9804, 0.9882); // 0xFFF8FAFC
  static const textPrimary = PdfColor(0.1216, 0.1608, 0.2157); // 0xFF1F2937
  static const textSecondary = PdfColor(0.4196, 0.4471, 0.5020); // 0xFF6B7280
  static const statusGrey = PdfColor(0.3922, 0.4549, 0.5451); // 0xFF64748B
  static const border = PdfColor(0.8980, 0.9059, 0.9216); // 0xFFE5E7EB
  static const disabled = PdfColor(0.7961, 0.8353, 0.8824); // 0xFFCBD5E1
  static const activeSurface = PdfColor(0.9098, 0.9608, 0.9333); // 0xFFE8F5EE
  static const negativeSurface = PdfColor(0.9961, 0.9490, 0.9490); // 0xFFFEF2F2
  static const infoSurface = PdfColor(0.9373, 0.9647, 1.0000); // 0xFFEFF6FF
  static const warningSurface = PdfColor(1.0000, 0.9843, 0.9216); // 0xFFFFFBEB
  // Legacy material shades still used by certificate/invoice tables.
  static const grey200 = PdfColor(0.9333, 0.9333, 0.9333); // 0xFFEEEEEE
  static const grey300 = PdfColor(0.8784, 0.8784, 0.8784); // 0xFFE0E0E0
  static const grey400 = PdfColor(0.7412, 0.7412, 0.7412); // 0xFFBDBDBD
  static const grey600 = PdfColor(0.4588, 0.4588, 0.4588); // 0xFF757575
  static const grey700 = PdfColor(0.3804, 0.3804, 0.3804); // 0xFF616161
  static const amber = PdfColor(1.0000, 0.7569, 0.0275); // 0xFFFFC107
  static const amber200 = PdfColor(1.0000, 0.8784, 0.5098); // 0xFFFFE082
  static const blue900 = PdfColor(0.0510, 0.2784, 0.6314); // 0xFF0D47A1
  static const green700 = PdfColor(0.2196, 0.5569, 0.2353); // 0xFF388E3C
  static const green900 = PdfColor(0.1059, 0.3686, 0.1255); // 0xFF1B5E20
  static const red700 = PdfColor(0.8275, 0.1843, 0.1843); // 0xFFD32F2F
  static const green800 = PdfColor(0.1804, 0.4902, 0.1961); // 0xFF2E7D32
  static const grey900 = PdfColor(0.1294, 0.1294, 0.1294); // 0xFF212121
  static const red900 = PdfColor(0.7176, 0.1098, 0.1098); // 0xFFB71C1C
}

/// Paper is a country/industry pack choice, never hardcoded per document.
enum TmgPdfPaper { a4, letter, thermal80 }

extension TmgPdfPaperFormat on TmgPdfPaper {
  PdfPageFormat get format => switch (this) {
    TmgPdfPaper.a4 => PdfPageFormat.a4,
    TmgPdfPaper.letter => PdfPageFormat.letter,
    TmgPdfPaper.thermal80 => const PdfPageFormat(
      80 * PdfPageFormat.mm,
      double.infinity,
    ),
  };
  pw.EdgeInsets get margin => switch (this) {
    TmgPdfPaper.thermal80 => const pw.EdgeInsets.all(12),
    _ => const pw.EdgeInsets.fromLTRB(36, 32, 36, 40),
  };
}

class TmgPdfText {
  static final title = pw.TextStyle(
    fontSize: 20,
    fontWeight: pw.FontWeight.bold,
    color: TmgPdfColors.brand,
  );
  static final heading = pw.TextStyle(
    fontSize: 12,
    fontWeight: pw.FontWeight.bold,
    color: TmgPdfColors.brand,
  );
  static const body = pw.TextStyle(
    fontSize: 10,
    color: TmgPdfColors.textPrimary,
  );
  static const muted = pw.TextStyle(
    fontSize: 9,
    color: TmgPdfColors.textSecondary,
  );
  static const small = pw.TextStyle(
    fontSize: 8,
    color: TmgPdfColors.textSecondary,
  );
  static final tableHeader = pw.TextStyle(
    fontSize: 9,
    fontWeight: pw.FontWeight.bold,
    color: TmgPdfColors.onBrand,
  );
  static final total = pw.TextStyle(
    fontSize: 12,
    fontWeight: pw.FontWeight.bold,
    color: TmgPdfColors.brand,
  );
}

/// Single RTL gate: every PDF page body goes through here.
pw.Widget tmgPdfDirection({required bool isRtl, required pw.Widget child}) {
  return pw.Directionality(
    textDirection: isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
    child: child,
  );
}
