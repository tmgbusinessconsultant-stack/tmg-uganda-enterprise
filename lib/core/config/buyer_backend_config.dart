class BuyerBackendConfig {
  static const String appBrandName = String.fromEnvironment(
    'APP_BRAND_NAME',
    defaultValue: 'TMG Enterprise',
  );

  static const String defaultCurrencyCode = String.fromEnvironment(
    'DEFAULT_CURRENCY_CODE',
    defaultValue: 'USD',
  );

  static const String baseUrl = String.fromEnvironment(
    'TMG_FUNCTIONS_BASE_URL',
    defaultValue: 'https://tmg-render-backend.onrender.com',
  );

  static String get normalizedBaseUrl {
    final trimmed = baseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static String get aiProxyUrl =>
      normalizedBaseUrl.isEmpty ? '' : '$normalizedBaseUrl/api/ai-proxy';

  static bool get isConfigured =>
      normalizedBaseUrl.isNotEmpty &&
      (normalizedBaseUrl.startsWith('https://') ||
          normalizedBaseUrl.startsWith('http://localhost'));
}
