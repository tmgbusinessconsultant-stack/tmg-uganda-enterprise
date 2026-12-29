/// Global language catalog. ACTIVE = UI + PDF labels exist today.
/// PLANNED = registered for roadmap, NOT translated. Never offer
/// a PLANNED language in UI until labels + font + shaping are proven.
enum TmgLanguageStatus { active, planned }

enum TmgScript {
  latin,
  arabic,
  devanagari,
  bengali,
  cyrillic,
  han,
  kana,
  hangul,
  ethiopic,
  thai,
  hebrew,
  tamil,
  telugu,
}

class TmgLanguage {
  final String code;
  final String englishName;
  final TmgScript script;
  final bool isRtl;
  final int tier; // 1 global, 2 Africa strategic, 3 expansion
  final TmgLanguageStatus status;
  final String? pdfFontAsset; // null = font not bundled yet
  const TmgLanguage(
    this.code,
    this.englishName,
    this.script, {
    this.isRtl = false,
    required this.tier,
    this.status = TmgLanguageStatus.planned,
    this.pdfFontAsset,
  });
  bool get pdfReady =>
      status == TmgLanguageStatus.active && pdfFontAsset != null;
}

class TmgLanguageCatalog {
  static const _latin = 'assets/fonts/NotoSans-Regular.ttf';
  static const _arabic = 'assets/fonts/NotoSansArabic-Regular.ttf';
  static const List<TmgLanguage> all = [
    // Tier 1: most used globally
    TmgLanguage(
      'en',
      'English',
      TmgScript.latin,
      tier: 1,
      status: TmgLanguageStatus.active,
      pdfFontAsset: _latin,
    ),
    TmgLanguage('zh', 'Mandarin Chinese', TmgScript.han, tier: 1),
    TmgLanguage('hi', 'Hindi', TmgScript.devanagari, tier: 1),
    TmgLanguage(
      'es',
      'Spanish',
      TmgScript.latin,
      tier: 1,
      pdfFontAsset: _latin,
    ),
    TmgLanguage(
      'ar',
      'Arabic',
      TmgScript.arabic,
      isRtl: true,
      tier: 1,
      status: TmgLanguageStatus.active,
      pdfFontAsset: _arabic,
    ),
    TmgLanguage('fr', 'French', TmgScript.latin, tier: 1, pdfFontAsset: _latin),
    TmgLanguage('bn', 'Bengali', TmgScript.bengali, tier: 1),
    TmgLanguage(
      'pt',
      'Portuguese',
      TmgScript.latin,
      tier: 1,
      pdfFontAsset: _latin,
    ),
    TmgLanguage(
      'id',
      'Indonesian',
      TmgScript.latin,
      tier: 1,
      pdfFontAsset: _latin,
    ),
    TmgLanguage(
      'ur',
      'Urdu',
      TmgScript.arabic,
      isRtl: true,
      tier: 1,
      pdfFontAsset: _arabic,
    ),
    TmgLanguage('ru', 'Russian', TmgScript.cyrillic, tier: 1),
    // Tier 2: Africa strategic
    TmgLanguage(
      'sw',
      'Swahili',
      TmgScript.latin,
      tier: 2,
      status: TmgLanguageStatus.active,
      pdfFontAsset: _latin,
    ),
    TmgLanguage(
      'lg',
      'Luganda',
      TmgScript.latin,
      tier: 2,
      status: TmgLanguageStatus.active,
      pdfFontAsset: _latin,
    ),
    TmgLanguage('ha', 'Hausa', TmgScript.latin, tier: 2, pdfFontAsset: _latin),
    TmgLanguage('am', 'Amharic', TmgScript.ethiopic, tier: 2),
    TmgLanguage('yo', 'Yoruba', TmgScript.latin, tier: 2, pdfFontAsset: _latin),
    TmgLanguage('ig', 'Igbo', TmgScript.latin, tier: 2, pdfFontAsset: _latin),
    TmgLanguage('zu', 'Zulu', TmgScript.latin, tier: 2, pdfFontAsset: _latin),
    TmgLanguage('so', 'Somali', TmgScript.latin, tier: 2, pdfFontAsset: _latin),
    TmgLanguage(
      'rw',
      'Kinyarwanda',
      TmgScript.latin,
      tier: 2,
      pdfFontAsset: _latin,
    ),
    // Tier 3: expansion
    TmgLanguage('de', 'German', TmgScript.latin, tier: 3, pdfFontAsset: _latin),
    TmgLanguage('ja', 'Japanese', TmgScript.kana, tier: 3),
    TmgLanguage('ko', 'Korean', TmgScript.hangul, tier: 3),
    TmgLanguage(
      'tr',
      'Turkish',
      TmgScript.latin,
      tier: 3,
      pdfFontAsset: _latin,
    ),
    TmgLanguage(
      'vi',
      'Vietnamese',
      TmgScript.latin,
      tier: 3,
      pdfFontAsset: _latin,
    ),
    TmgLanguage('th', 'Thai', TmgScript.thai, tier: 3),
    TmgLanguage(
      'it',
      'Italian',
      TmgScript.latin,
      tier: 3,
      pdfFontAsset: _latin,
    ),
    TmgLanguage(
      'fa',
      'Persian',
      TmgScript.arabic,
      isRtl: true,
      tier: 3,
      pdfFontAsset: _arabic,
    ),
    TmgLanguage('he', 'Hebrew', TmgScript.hebrew, isRtl: true, tier: 3),
    TmgLanguage('ta', 'Tamil', TmgScript.tamil, tier: 3),
    TmgLanguage('te', 'Telugu', TmgScript.telugu, tier: 3),
    TmgLanguage('mr', 'Marathi', TmgScript.devanagari, tier: 3),
    TmgLanguage('uk', 'Ukrainian', TmgScript.cyrillic, tier: 3),
  ];
  static TmgLanguage? byCode(String? raw) {
    if (raw == null) return null;
    final c = raw.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    for (final l in all) {
      if (l.code == c) return l;
    }
    return null;
  }

  static List<TmgLanguage> get active =>
      all.where((l) => l.status == TmgLanguageStatus.active).toList();

  /// Scripts still needing a bundled Noto font before PDF support.
  static Set<TmgScript> get missingPdfScripts =>
      all.where((l) => l.pdfFontAsset == null).map((l) => l.script).toSet();
}
