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
  static const double step1 = 4;
  static const double step2 = 8;
  static const double step3 = 12;
  static const double step4 = 16;
  static const double step5 = 24;
  static const double step6 = 32;
  static const double step7 = 40;
  static const double step8 = 48;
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
  static const double hero = 24;
  static const double pill = 999;
  static const BorderRadius card = BorderRadius.all(Radius.circular(md));
}

/// Type scale: KPI value is the largest thing on a dashboard (Few).
/// Tabular figures so numbers align and do not jitter on update.
class TmgType {
  // TMG Text Standard v1: Material 3 floor + operational density.
  static const TextStyle caption = TextStyle(
    fontSize: 12,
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
    fontSize: 12,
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
  static const double controlHeightMd = 48;
  static const double controlHeightLg = 48;
  static const Color focusRing = Color(0xFF0F62FE);
}

abstract final class TmgElevation {
  static const double flat = 0;
  static const double raised = 1;
  static const double menu = 3;
  static const double dialog = 3;
}

abstract final class TmgTheme {
  static ThemeData light() => _build(
    brightness: Brightness.light,
    background: TmgColors.background,
    surface: TmgColors.surface,
    surfaceElevated: Colors.white,
    primary: TmgColors.primaryNavy,
    onPrimary: Colors.white,
    secondary: TmgColors.accentGold,
    onSurface: TmgColors.textPrimary,
    textSecondary: TmgColors.textSecondary,
    border: TmgColors.border,
    error: TmgColors.negative,
  );

  static ThemeData dark() => _build(
    brightness: Brightness.dark,
    background: TmgDarkColors.background,
    surface: TmgDarkColors.surface,
    surfaceElevated: TmgDarkColors.surfaceElevated,
    primary: const Color(0xFF9CC7F4),
    onPrimary: const Color(0xFF10243A),
    secondary: const Color(0xFFF4B400),
    onSurface: TmgDarkColors.textPrimary,
    textSecondary: TmgDarkColors.textSecondary,
    border: TmgDarkColors.border,
    error: const Color(0xFFFF8A80),
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color surfaceElevated,
    required Color primary,
    required Color onPrimary,
    required Color secondary,
    required Color onSurface,
    required Color textSecondary,
    required Color border,
    required Color error,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: TmgColors.primaryNavy,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          secondary: secondary,
          surface: surface,
          onSurface: onSurface,
          error: error,
          onError: isDark ? const Color(0xFF3B0A0A) : Colors.white,
        );
    final borderRadius = BorderRadius.circular(TmgRadius.md);
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TmgRadius.sm),
      borderSide: BorderSide(color: border),
    );
    final focusOutline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TmgRadius.sm),
      borderSide: const BorderSide(color: TmgControlTokens.focusRing, width: 2),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      focusColor: TmgControlTokens.focusRing.withValues(
        alpha: isDark ? 0.35 : 0.24,
      ),
      dividerColor: border,
      textTheme: TextTheme(
        displayLarge: TmgType.display.copyWith(color: onSurface),
        headlineMedium: TmgType.headline.copyWith(color: onSurface),
        titleLarge: TmgType.titleLg.copyWith(color: onSurface),
        titleMedium: TmgType.title.copyWith(color: onSurface),
        bodyLarge: TmgType.bodyLg.copyWith(color: onSurface),
        bodyMedium: TmgType.body.copyWith(color: onSurface),
        bodySmall: TmgType.bodySm.copyWith(color: textSecondary),
        labelLarge: TmgType.button.copyWith(color: onSurface),
        labelMedium: TmgType.label.copyWith(color: onSurface),
        labelSmall: TmgType.caption.copyWith(color: textSecondary),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: TmgElevation.flat,
      ),
      dividerTheme: DividerThemeData(space: 1, thickness: 1, color: border),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: TmgSpacing.md),
        minVerticalPadding: TmgSpacing.sm,
        minTileHeight: TmgControlTokens.controlHeightMd,
      ),
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: TmgElevation.flat,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        constraints: const BoxConstraints(
          minHeight: TmgControlTokens.controlHeightMd,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: TmgSpacing.md,
          vertical: TmgSpacing.smd,
        ),
        border: outline,
        enabledBorder: outline,
        focusedBorder: focusOutline,
        errorBorder: outline.copyWith(borderSide: BorderSide(color: error)),
        focusedErrorBorder: focusOutline.copyWith(
          borderSide: BorderSide(color: error, width: 2),
        ),
        labelStyle: TextStyle(color: textSecondary),
        hintStyle: TextStyle(color: textSecondary),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: TmgElevation.dialog,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TmgRadius.lg),
        ),
        titleTextStyle: TmgType.title.copyWith(color: onSurface),
        contentTextStyle: TmgType.body.copyWith(color: onSurface, height: 1.5),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        elevation: TmgElevation.dialog,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(TmgRadius.lg),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? surfaceElevated : TmgColors.deepNavy,
        contentTextStyle: TmgType.body.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: borderRadius),
        actionTextColor: TmgColors.executiveGold,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          minimumSize: const Size(48, TmgControlTokens.controlHeightMd),
          textStyle: TmgType.button,
          shape: RoundedRectangleBorder(borderRadius: borderRadius),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: TmgElevation.flat,
          minimumSize: const Size(48, TmgControlTokens.controlHeightMd),
          textStyle: TmgType.button,
          shape: RoundedRectangleBorder(borderRadius: borderRadius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: border),
          minimumSize: const Size(48, TmgControlTokens.controlHeightMd),
          textStyle: TmgType.button,
          shape: RoundedRectangleBorder(borderRadius: borderRadius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, TmgControlTokens.controlHeightMd),
          textStyle: TmgType.button,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            TmgControlTokens.controlHeightMd,
            TmgControlTokens.controlHeightMd,
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: isDark
            ? TmgDarkColors.surfaceElevated
            : TmgColors.activeSurface,
        elevation: TmgElevation.flat,
        labelTextStyle: WidgetStatePropertyAll(
          TmgType.caption.copyWith(color: onSurface),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: background,
        indicatorColor: isDark
            ? TmgDarkColors.surfaceElevated
            : TmgColors.activeSurface,
        selectedIconTheme: IconThemeData(color: primary, size: 24),
        unselectedIconTheme: IconThemeData(color: textSecondary, size: 24),
        selectedLabelTextStyle: TmgType.caption.copyWith(
          color: primary,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TmgType.caption.copyWith(
          color: textSecondary,
        ),
      ),
    );
  }
}
