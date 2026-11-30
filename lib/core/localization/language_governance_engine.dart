enum SupportedLanguage {
  english('en', 'English', false),
  arabic('ar', 'العربية', true);
  final String code; final String nativeLabel; final bool isRtl; const SupportedLanguage(this.code, this.nativeLabel, this.isRtl);
  static SupportedLanguage fromCode(String? raw) { final normalized = (raw ?? '').trim().toLowerCase(); if (normalized == 'ar' || normalized.startsWith('ar_') || normalized == 'arabic') return SupportedLanguage.arabic; return SupportedLanguage.english; }
  static SupportedLanguage? tryParse(String? raw) { if (raw == null || raw.trim().isEmpty) return null; final normalized = raw.trim().toLowerCase(); if (normalized == 'ar' || normalized.startsWith('ar_') || normalized == 'arabic') return SupportedLanguage.arabic; if (normalized == 'en' || normalized.startsWith('en_') || normalized == 'english') return SupportedLanguage.english; return null; }
}
class LanguageLocaleProfile {
  final SupportedLanguage language; final String localeCode; const LanguageLocaleProfile({required this.language, required this.localeCode});
  String get languageCode => language.code; bool get isRtl => language.isRtl;
  static LanguageLocaleProfile resolveForCurrency({required SupportedLanguage language, required String currencyCode}) {
    final curr = currencyCode.trim().toUpperCase();
    final region = switch (curr) { 'QAR' => 'QA', 'AED' => 'AE', 'SAR' => 'SA', 'KES' => 'KE', 'TZS' => 'TZ', 'INR' => 'IN', 'USD' => 'US', _ => 'UG' };
    return LanguageLocaleProfile(language: language, localeCode: '${language.code}_$region');
  }
}
enum TranslationVerificationStatus { verified('VERIFIED'), reviewRequired('REVIEW_REQUIRED'), draft('DRAFT'); final String code; const TranslationVerificationStatus(this.code); }
class RegulatedMessageTemplate {
  final String templateKey; final SupportedLanguage language; final TranslationVerificationStatus status; final String verifiedBody; final String reviewerRole;
  const RegulatedMessageTemplate({required this.templateKey, required this.language, required this.status, required this.verifiedBody, this.reviewerRole = 'Legal & Compliance Governance'});
  bool get isApprovedForDispatch => status == TranslationVerificationStatus.verified;
}
class RegulatedTemplateVault {
  static const Map<String, RegulatedMessageTemplate> _templates = {
    'refund_guidance|en': RegulatedMessageTemplate(templateKey: 'refund_guidance', language: SupportedLanguage.english, status: TranslationVerificationStatus.verified, verifiedBody: '{greeting} Regarding your refund inquiry for {brand} ({ref}): Approved returns and exchanges are accepted within 7 days with the original receipt and items in unopened, resaleable condition. Please reply with your receipt number to initiate verification.'),
    'refund_guidance|ar': RegulatedMessageTemplate(templateKey: 'refund_guidance', language: SupportedLanguage.arabic, status: TranslationVerificationStatus.verified, verifiedBody: '{greeting} بخصوص طلب الاسترجاع لدى {brand} (مرجع: {ref}): يُقبل الاسترجاع أو الاستبدال خلال 7 أيام من تاريخ الشراء بشرط إحضار الإيصال الأصلي وأن تكون المنتجات بحالتها الأصلية غير مفتوحة. يرجى تزويدنا برقم الإيصال لمباشرة المراجعة.'),
    'payment_reminder|en': RegulatedMessageTemplate(templateKey: 'payment_reminder', language: SupportedLanguage.english, status: TranslationVerificationStatus.verified, verifiedBody: '{greeting} Friendly payment reminder from {brand} for balance {amount} ({ref}). Please settle via {payment_methods}.'),
    'payment_reminder|ar': RegulatedMessageTemplate(templateKey: 'payment_reminder', language: SupportedLanguage.arabic, status: TranslationVerificationStatus.verified, verifiedBody: '{greeting} تذكير ودي من {brand} بسداد الرصيد المستحق وقدره {amount} (مرجع: {ref}). يرجى السداد عبر {payment_methods}.'),
    'receipt_thanks|en': RegulatedMessageTemplate(templateKey: 'receipt_thanks', language: SupportedLanguage.english, status: TranslationVerificationStatus.verified, verifiedBody: '{greeting} Your official receipt ({ref}) from {brand} for {amount} is confirmed. Thank you for your business.'),
    'receipt_thanks|ar': RegulatedMessageTemplate(templateKey: 'receipt_thanks', language: SupportedLanguage.arabic, status: TranslationVerificationStatus.verified, verifiedBody: '{greeting} تم تأكيد إيصالك الرسمي ({ref}) من {brand} بقيمة {amount}. نشكركم على ثقتكم بنا.'),
    'receipt_legal_footer|en': RegulatedMessageTemplate(templateKey: 'receipt_legal_footer', language: SupportedLanguage.english, status: TranslationVerificationStatus.verified, verifiedBody: 'Thank you for your business. Keep this official receipt for warranty & returns.'),
    'receipt_legal_footer|ar': RegulatedMessageTemplate(templateKey: 'receipt_legal_footer', language: SupportedLanguage.arabic, status: TranslationVerificationStatus.verified, verifiedBody: 'شكراً لتعاملكم معنا. يرجى الاحتفاظ بهذا الإيصال الرسمي للمراجعة والاسترجاع.'),
  };
  static RegulatedMessageTemplate requireVerified({required String templateKey, required SupportedLanguage language}) {
    final key = '${templateKey.trim()}|${language.code}';
    final tpl = _templates[key] ?? _templates['${templateKey.trim()}|en'];
    if (tpl == null || !tpl.isApprovedForDispatch) throw StateError('Regulated template "$key" is not VERIFIED and cannot be dispatched.');
    return tpl;
  }
}
class LanguagePrecedenceEngine {
  static SupportedLanguage resolve({SupportedLanguage? customerManualSelection, SupportedLanguage? staffManualSelection, SupportedLanguage? aiDetectedLanguage, SupportedLanguage? businessDefaultLanguage}) {
    if (customerManualSelection != null) return customerManualSelection;
    if (staffManualSelection != null) return staffManualSelection;
    if (aiDetectedLanguage != null) return aiDetectedLanguage;
    if (businessDefaultLanguage != null) return businessDefaultLanguage;
    return SupportedLanguage.english;
  }
  static SupportedLanguage? detectFromText(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    final hasArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(input);
    if (hasArabic) return SupportedLanguage.arabic;
    final hasLatin = RegExp(r'[A-Za-z]').hasMatch(input);
    if (hasLatin) return SupportedLanguage.english;
    return null;
  }
}
class BidiTextIsolator {
  static const String _lri = '\u2066'; static const String _pdi = '\u2069';
  static String isolateLtr(String value) { final trimmed = value.trim(); if (trimmed.isEmpty) return trimmed; return '$_lri$trimmed$_pdi'; }
}
