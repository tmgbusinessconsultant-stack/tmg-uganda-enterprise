import 'package:flutter/material.dart';

/// TMG Executive Design System tokens.
/// Research basis: Microsoft Power BI guidance, NN/g dashboard UX,
/// Stephen Few (KPI context, sparklines, bullet graphs over gauges).
/// Rule: color = status/exception only, never decoration alone.
class TmgColors {
  static const Color primaryNavy = Color(0xFF0F2942);
  static const Color deepNavy = Color(0xFF132238);
  static const Color accentGold = Color(0xFFD97706);
  static const Color executiveGold = Color(0xFFF4B400);
  static const Color statusGreen = Color(0xFF16A34A);
  static const Color executiveGreen = Color(0xFF0F8A5F);
  static const Color activeSurface = Color(0xFFE8F5EE);
  static const Color statusYellow = Color(0xFFEAB308);
  static const Color statusRed = Color(0xFFDC2626);
  static const Color statusGrey = Color(0xFF64748B);
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color textDark = Color(0xFF1F2937);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color borderSubtle = Color(0xFFE5E7EB);
  static const Color negativeSurface = Color(0xFFFEF2F2);
  static const Color infoSurface = Color(0xFFEFF6FF);
  static const Color warningSurface = Color(0xFFFFFBEB);

  // Semantic aliases: new code uses these names only.
  static const Color brand = primaryNavy;
  static const Color positive = executiveGreen;
  static const Color negative = statusRed;
  static const Color warning = accentGold;
  static const Color surface = Colors.white;
  static const Color background = bgLight;
  static const Color textPrimary = textDark;
  static const Color textSecondary = textMuted;
  static const Color border = borderSubtle;
  static const Color borderControl = Color(
    0xFF94A3B8,
  ); // control boundaries, WCAG 3:1
  static const Color info = Color(0xFF0F62FE);
  static const Color onBrand = Colors.white;
  static const Color onBrandMuted = Colors.white70;
  static const Color onBrand54 = Colors.white54;
  static const Color disabled = Color(0xFFCBD5E1);
  static const Color transparent = Colors.transparent;
}

class TmgSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double smd = 12;
  static const double mlg = 20;
  static const double huge = 40;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
  static const double gutter = 12; // between same-role cards
  static const double page = 16; // page margin, mobile
}

class TmgRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double xs = 4;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
  static const BorderRadius card = BorderRadius.all(Radius.circular(md));
}

/// Type scale: KPI value is the largest thing on a dashboard (Few).
/// Tabular figures so numbers align and do not jitter on update.
class TmgType {
  // TMG Text Standard v1: Material3 floor + Polaris density. No .5, nothing <11.
  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: TmgColors.textSecondary,
    height: 1.35,
  );
  static const TextStyle label = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: TmgColors.textPrimary,
    height: 1.35,
  );
  static const TextStyle bodySm = TextStyle(
    fontSize: 13,
    color: TmgColors.textPrimary,
    height: 1.4,
  );
  static const TextStyle body = TextStyle(
    fontSize: 14,
    color: TmgColors.textPrimary,
    height: 1.45,
  );
  static const TextStyle bodyLg = TextStyle(
    fontSize: 16,
    color: TmgColors.textPrimary,
    height: 1.5,
  );
  static const TextStyle title = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: TmgColors.textPrimary,
    height: 1.3,
  );
  static const TextStyle titleLg = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: TmgColors.textPrimary,
    height: 1.25,
  );
  static const TextStyle headline = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: TmgColors.textPrimary,
    height: 1.2,
  );
  static const TextStyle display = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    color: TmgColors.textPrimary,
    height: 1.15,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle money = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: TmgColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle moneyLg = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    color: TmgColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle button = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  // Legacy aliases (keep callers working)
  static const TextStyle kpiValue = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: TmgColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
    height: 1.15,
  );
  static const TextStyle kpiLabel = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    color: TmgColors.textSecondary,
  );
  static const TextStyle delta = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const TextStyle sectionTitle = title;
  static const TextStyle sectionSubtitle = TextStyle(
    fontSize: 12,
    color: TmgColors.textSecondary,
    height: 1.35,
  );
}

class TmgFormat {
  /// KPI money: 3-5 significant digits, no cents at/above 1,000.
  /// Detail/receipt views keep full precision via CurrencyService.
  static String kpiMoney(String currency, double amount) {
    final neg = amount < 0;
    final abs = amount.abs();
    final String body;
    if (abs >= 1000000) {
      body = '${(abs / 1000000).toStringAsFixed(abs >= 10000000 ? 1 : 2)}M';
    } else if (abs >= 1000) {
      body = _group(abs.round().toString());
    } else if (abs == abs.roundToDouble()) {
      body = abs.round().toString();
    } else {
      body = abs.toStringAsFixed(2);
    }
    return '${neg ? '-' : ''}$currency $body';
  }

  static String _group(String digits) {
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return buf.toString();
  }
}

/// TMG-EP04 Semantic Dark Tokens, Control Heights & Material 3 Themes
class TmgDarkColors {
  static const Color background = Color(0xFF09131F);
  static const Color surface = Color(0xFF0F2137);
  static const Color surfaceElevated = Color(0xFF162D4A);
  static const Color border = Color(0xFF233E63);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
}

class TmgControlTokens {
  static const double controlHeightSm = 36;
  static const double controlHeightMd = 44;
  static const double controlHeightLg = 48;
  static const Color focusRing = Color(0xFF0F62FE);
}

abstract final class TmgTheme {
  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: TmgColors.primaryNavy,
        primary: TmgColors.primaryNavy,
        secondary: TmgColors.accentGold,
        surface: TmgColors.surface,
        error: TmgColors.negative,
      ),
      scaffoldBackgroundColor: TmgColors.background,
      focusColor: TmgControlTokens.focusRing.withValues(alpha: 0.24),
      dividerColor: TmgColors.border,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: TmgColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: TmgSpacing.smd,
          vertical: TmgSpacing.smd,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TmgRadius.sm),
          borderSide: const BorderSide(color: TmgColors.borderControl),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TmgRadius.sm),
          borderSide: const BorderSide(color: TmgColors.borderControl),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TmgRadius.sm),
          borderSide: const BorderSide(
            color: TmgControlTokens.focusRing,
            width: 2,
          ),
        ),
      ),
    );
  }

  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        brightness: Brightness.dark,
        seedColor: TmgColors.primaryNavy,
        primary: const Color(0xFF60A5FA),
        secondary: TmgColors.executiveGold,
        surface: TmgDarkColors.surface,
        error: const Color(0xFFF87171),
      ),
      scaffoldBackgroundColor: TmgDarkColors.background,
      focusColor: TmgControlTokens.focusRing.withValues(alpha: 0.35),
      dividerColor: TmgDarkColors.border,
    );
  }
}
