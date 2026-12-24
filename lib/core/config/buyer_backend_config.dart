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
    defaultValue: 'https://onrender.com',
  );

  static bool enforceBuyerIsolation = false;

  static String get normalizedBaseUrl {
    final trimmed = baseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static String get aiProxyUrl =>
      normalizedBaseUrl.isEmpty ? '' : '$normalizedBaseUrl/api/ai-proxy';

  static bool get isConfigured => validateForBuyerDeployment() == null;

  static String? validateForBuyerDeployment({String? overrideUrl}) {
    final candidate = (overrideUrl ?? normalizedBaseUrl).trim();
    if (candidate.isEmpty) {
      return 'Buyer backend URL (TMG_FUNCTIONS_BASE_URL) is missing.';
    }
    final uri = Uri.tryParse(candidate);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Buyer backend URL is invalid: $candidate';
    }
    final isLocalhost = uri.host == 'localhost' || uri.host == '127.0.0.1';
    if (uri.scheme != 'https' && !(isLocalhost && uri.scheme == 'http')) {
      return 'Buyer backend URL must use HTTPS.';
    }
    if (uri.host.toLowerCase().contains('onrender.com')) {
      return 'Buyer backend URL must not point to TMG production infrastructure.';
    }
    return null;
  }
}
