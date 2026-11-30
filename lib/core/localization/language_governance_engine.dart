/// Phase 9.3.1 — Phase A (English + Arabic) & Phase B (Swahili + Luganda)
/// Strict language governance preventing raw string drift across services
enum SupportedLanguage {
  english('en', 'English', false),
  arabic('ar', 'العربية', true),
  swahili('sw', 'Kiswahili', false),
  luganda('lg', 'Oluganda', false);

  final String code;
  final String nativeLabel;
  final bool isRtl;
  const SupportedLanguage(this.code, this.nativeLabel, this.isRtl);

  static SupportedLanguage fromCode(String? raw) {
    return tryParse(raw) ?? SupportedLanguage.english;
  }

  static SupportedLanguage? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'ar' || normalized.startsWith('ar_') || normalized == 'arabic') {
      return SupportedLanguage.arabic;
    }
    if (normalized == 'sw' || normalized.startsWith('sw_') || normalized == 'swahili' || normalized == 'kiswahili') {
      return SupportedLanguage.swahili;
    }
    if (normalized == 'lg' || normalized.startsWith('lg_') || normalized == 'luganda' || normalized == 'oluganda') {
      return SupportedLanguage.luganda;
    }
    if (normalized == 'en' || normalized.startsWith('en_') || normalized == 'english') {
      return SupportedLanguage.english;
    }
    return null;
  }
}

/// Separates Prose Language ('en'/'ar'/'sw'/'lg') from Formatting Locale ('ar_QA', 'sw_KE', 'lg_UG', etc.)
class LanguageLocaleProfile {
  final SupportedLanguage language;
  final String localeCode;

  const LanguageLocaleProfile({
    required this.language,
    required this.localeCode,
  });

  String get languageCode => language.code;
  bool get isRtl => language.isRtl;

  static LanguageLocaleProfile resolveForCurrency({
    required SupportedLanguage language,
    required String currencyCode,
  }) {
    final curr = currencyCode.trim().toUpperCase();
    final region = switch (curr) {
      'QAR' => 'QA',
      'AED' => 'AE',
      'SAR' => 'SA',
      'KES' => 'KE',
      'TZS' => 'TZ',
      'RWF' => 'RW',
      'INR' => 'IN',
      'USD' => 'US',
      _ => 'UG',
    };
    return LanguageLocaleProfile(
      language: language,
      localeCode: '${language.code}_$region',
    );
  }
}

/// Verification gate for regulated legal, refund, payment & compliance templates
enum TranslationVerificationStatus {
  verified('VERIFIED'),
  reviewRequired('REVIEW_REQUIRED'),
  draft('DRAFT');

  final String code;
  const TranslationVerificationStatus(this.code);
}

class RegulatedMessageTemplate {
  final String templateKey;
  final SupportedLanguage language;
  final TranslationVerificationStatus status;
  final String verifiedBody;
  final String reviewerRole;

  const RegulatedMessageTemplate({
    required this.templateKey,
    required this.language,
    required this.status,
    required this.verifiedBody,
    this.reviewerRole = 'Legal & Compliance Governance',
  });

  bool get isApprovedForDispatch => status == TranslationVerificationStatus.verified;
}

/// Human-authored, legally reviewed Phase A (en, ar) + Phase B (sw, lg) template repository
class RegulatedTemplateVault {
  static const Map<String, RegulatedMessageTemplate> _templates = {
    'refund_guidance|en': RegulatedMessageTemplate(
      templateKey: 'refund_guidance',
      language: SupportedLanguage.english,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Regarding your refund inquiry for {brand} ({ref}): Approved returns and exchanges are accepted within 7 days with the original receipt and items in unopened, resaleable condition. Please reply with your receipt number to initiate verification.',
    ),
    'refund_guidance|ar': RegulatedMessageTemplate(
      templateKey: 'refund_guidance',
      language: SupportedLanguage.arabic,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} بخصوص طلب الاسترجاع لدى {brand} (مرجع: {ref}): يُقبل الاسترجاع أو الاستبدال خلال 7 أيام من تاريخ الشراء بشرط إحضار الإيصال الأصلي وأن تكون المنتجات بحالتها الأصلية غير مفتوحة. يرجى تزويدنا برقم الإيصال لمباشرة المراجعة.',
    ),
    'refund_guidance|sw': RegulatedMessageTemplate(
      templateKey: 'refund_guidance',
      language: SupportedLanguage.swahili,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Kuhusu ombi lako la kurejesha bidhaa katika {brand} (Kumbukumbu: {ref}): Marejesho au kubadilisha bidhaa hukubaliwa ndani ya siku 7 ukiwa na risiti halisi na bidhaa ikiwa haijafunguliwa. Tafadhali tuma nambari ya risiti yako ili tuanze uhakiki.',
    ),
    'refund_guidance|lg': RegulatedMessageTemplate(
      templateKey: 'refund_guidance',
      language: SupportedLanguage.luganda,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Ku bikwata ku kusaba kwo okuzzaayo ebintu mu {brand} (Ennamba: {ref}): Okuzzaayo oba okukyusa ebintu kukkirizibwa mu nnaku 7 nga olina lisiiti entongole era nga ebintu tebisumuluddwa. Mwattu tuweereze ennamba ya lisiiti yo tutandike okwekeneenya.',
    ),
    'payment_reminder|en': RegulatedMessageTemplate(
      templateKey: 'payment_reminder',
      language: SupportedLanguage.english,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Friendly payment reminder from {brand} for balance {amount} ({ref}). Please settle via {payment_methods}.',
    ),
    'payment_reminder|ar': RegulatedMessageTemplate(
      templateKey: 'payment_reminder',
      language: SupportedLanguage.arabic,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} تذكير ودي من {brand} بسداد الرصيد المستحق وقدره {amount} (مرجع: {ref}). يرجى السداد عبر {payment_methods}.',
    ),
    'payment_reminder|sw': RegulatedMessageTemplate(
      templateKey: 'payment_reminder',
      language: SupportedLanguage.swahili,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Ukumbusho wa kirafiki kutoka {brand} kuhusu salio la malipo {amount} ({ref}). Tafadhali lipa kupitia {payment_methods}.',
    ),
    'payment_reminder|lg': RegulatedMessageTemplate(
      templateKey: 'payment_reminder',
      language: SupportedLanguage.luganda,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Okujjukiza mu mukwano okuva ewa {brand} ku bbanja erisigaddeyo erya {amount} ({ref}). Mwattu sasula ng\'oyita mu {payment_methods}.',
    ),
    'receipt_thanks|en': RegulatedMessageTemplate(
      templateKey: 'receipt_thanks',
      language: SupportedLanguage.english,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Your official receipt ({ref}) from {brand} for {amount} is confirmed. Thank you for your business.',
    ),
    'receipt_thanks|ar': RegulatedMessageTemplate(
      templateKey: 'receipt_thanks',
      language: SupportedLanguage.arabic,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} تم تأكيد إيصالك الرسمي ({ref}) من {brand} بقيمة {amount}. نشكركم على ثقتكم بنا.',
    ),
    'receipt_thanks|sw': RegulatedMessageTemplate(
      templateKey: 'receipt_thanks',
      language: SupportedLanguage.swahili,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Risiti yako rasmi ({ref}) kutoka {brand} ya kiasi cha {amount} imethibitishwa. Asante kwa kufanya biashara nasi.',
    ),
    'receipt_thanks|lg': RegulatedMessageTemplate(
      templateKey: 'receipt_thanks',
      language: SupportedLanguage.luganda,
      status: TranslationVerificationStatus.verified,
      verifiedBody:
          '{greeting} Lisiiti yo entongole ({ref}) okuva ewa {brand} eya {amount} ekakasiddwa. Webale nnyo okukola naffe.',
    ),
    'receipt_legal_footer|en': RegulatedMessageTemplate(
      templateKey: 'receipt_legal_footer',
      language: SupportedLanguage.english,
      status: TranslationVerificationStatus.verified,
      verifiedBody: 'Thank you for your business. Keep this official receipt for warranty & returns.',
    ),
    'receipt_legal_footer|ar': RegulatedMessageTemplate(
      templateKey: 'receipt_legal_footer',
      language: SupportedLanguage.arabic,
      status: TranslationVerificationStatus.verified,
      verifiedBody: 'شكراً لتعاملكم معنا. يرجى الاحتفاظ بهذا الإيصال الرسمي للمراجعة والاسترجاع.',
    ),
    'receipt_legal_footer|sw': RegulatedMessageTemplate(
      templateKey: 'receipt_legal_footer',
      language: SupportedLanguage.swahili,
      status: TranslationVerificationStatus.verified,
      verifiedBody: 'Asante kwa biashara yako. Tafadhali tunza risiti hii rasmi kwa udhamini na marejesho.',
    ),
    'receipt_legal_footer|lg': RegulatedMessageTemplate(
      templateKey: 'receipt_legal_footer',
      language: SupportedLanguage.luganda,
      status: TranslationVerificationStatus.verified,
      verifiedBody: 'Webale nnyo okukola naffe. Tereka lisiiti eno entongole ku lw\'obukakafu n\'okuzzaayo ebintu.',
    ),
  };
  static RegulatedMessageTemplate requireVerified({
    required String templateKey,
    required SupportedLanguage language,
  }) {
    final key = '${templateKey.trim()}|${language.code}';
    final tpl = _templates[key] ?? _templates['${templateKey.trim()}|en'];
    if (tpl == null || !tpl.isApprovedForDispatch) {
      throw StateError(
        'Regulated template "$key" is not VERIFIED and cannot be dispatched.',
      );
    }
    return tpl;
  }
}
/// Frozen 5-Tier Language Precedence Engine:
/// 1. Customer Manual Selection
/// 2. Staff Manual Selection
/// 3. AI Detection (conservative threshold; never overrides 1 or 2)
/// 4. Business Default
/// 5. English Fallback
class LanguagePrecedenceEngine {
  static const Set _swahiliMarkers = {
    'habari',
    'asante',
    'tafadhali',
    'risiti',
    'malipo',
    'bidhaa',
    'salio',
    'ankara',
  };
  static const Set _lugandaMarkers = {
    'gyebale',
    'webale',
    'ssente',
    'ebintu',
    'lisiiti',
    'ebbanja',
    'mwattu',
    'kasitoma',
  };
  static SupportedLanguage resolve({
    SupportedLanguage? customerManualSelection,
    SupportedLanguage? staffManualSelection,
    SupportedLanguage? aiDetectedLanguage,
    SupportedLanguage? businessDefaultLanguage,
  }) {
    if (customerManualSelection != null) return customerManualSelection;
    if (staffManualSelection != null) return staffManualSelection;
    if (aiDetectedLanguage != null) return aiDetectedLanguage;
    if (businessDefaultLanguage != null) return businessDefaultLanguage;
    return SupportedLanguage.english;
  }
  /// Conservative script + marker detector:
  /// - Arabic Unicode block (\u0600-\u06FF) -> arabic
  /// - Swahili safe markers -> swahili
  /// - Luganda requires >= 2 safe markers (high confidence threshold) so mixed Luganda/English never misfires
  static SupportedLanguage? detectFromText(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(input)) {
      return SupportedLanguage.arabic;
    }
    final tokens = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return null;
    final lgHits = tokens.where(_lugandaMarkers.contains).length;
    if (lgHits >= 2) {
      return SupportedLanguage.luganda;
    }
    final swHits = tokens.where(_swahiliMarkers.contains).length;
    if (swHits >= 1) {
      return SupportedLanguage.swahili;
    }
    if (RegExp(r'[A-Za-z]').hasMatch(input)) {
      return SupportedLanguage.english;
    }
    return null;
  }
}
/// Unicode Bidirectional (BiDi) Isolator for mixed Arabic + English Brand + Currency Amounts
class BidiTextIsolator {
  static const String _lri = '\u2066';
  static const String _pdi = '\u2069';
  static String isolateLtr(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return '$_lri$trimmed$_pdi';
  }
}

/// Phase 9.3.1 — Phase C: Per-Business Boss Language Governance Store
class LanguageGovernancePolicyStore {
  static final Map<String, SupportedLanguage> _businessDefaults = <String, SupportedLanguage>{};
  static final Map<String, bool> _strictVerifiedOnly = <String, bool>{};

  static SupportedLanguage defaultLanguageForBusiness(String businessId) =>
      _businessDefaults[businessId.trim()] ?? SupportedLanguage.english;

  static bool isStrictVerifiedOnly(String businessId) =>
      _strictVerifiedOnly[businessId.trim()] ?? true;

  static void setBusinessLanguagePolicy({
    required String businessId,
    required SupportedLanguage defaultLanguage,
    bool? strictVerifiedOnly,
  }) {
    final key = businessId.trim();
    _businessDefaults[key] = defaultLanguage;
    if (strictVerifiedOnly != null) {
      _strictVerifiedOnly[key] = strictVerifiedOnly;
    }
  }

  static void resetForTesting() {
    _businessDefaults.clear();
    _strictVerifiedOnly.clear();
  }
}
