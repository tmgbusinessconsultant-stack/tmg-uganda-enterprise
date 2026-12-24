import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

import '../../core/config/buyer_backend_config.dart';

class TmgAiGatewayClient {
  static String get defaultGatewayUrl => BuyerBackendConfig.aiProxyUrl;
  static String get secondaryFirebaseGatewayUrl =>
      BuyerBackendConfig.aiProxyUrl;

  static String gatewayUrlOverride = '';
  static String? lastGatewayError;
  static bool isGatewayOnline = true;
  static bool isGeminiConfiguredOnServer = true;

  static Future<bool> refreshGatewayStatus() async {
    final client = httpClientOverride ?? http.Client();
    final shouldClose = httpClientOverride == null;
    try {
      final statusUri = resolvedUri.replace(path: '${resolvedUri.path}/status');
      final res = await client
          .get(statusUri)
          .timeout(const Duration(seconds: 35));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        isGatewayOnline = decoded['ok'] == true;
        isGeminiConfiguredOnServer = decoded['geminiConfigured'] != false;
        lastGatewayError = isGeminiConfiguredOnServer
            ? null
            : 'GEMINI_API_KEY not configured on Render';
        return isGatewayOnline && isGeminiConfiguredOnServer;
      }
      isGatewayOnline = false;
      lastGatewayError = 'Status HTTP ${res.statusCode}';
      return false;
    } catch (e) {
      isGatewayOnline = false;
      lastGatewayError = e.toString();
      return false;
    } finally {
      if (shouldClose) client.close();
    }
  }

  static http.Client? httpClientOverride;
  static Future<String?> Function()? idTokenProviderOverride;

  static const Set<String> _defaultApprovedModels = <String>{
    'gemini-2.5-flash',
    'gemini-2.5-pro',
    'gemini-2.0-flash',
  };

  static Future<bool> defaultFailClosedPolicyEvaluator({
    required String businessId,
    required String requestedModel,
  }) async {
    if (businessId.trim().isEmpty) return false;
    return _defaultApprovedModels.contains(requestedModel.trim());
  }

  static Future<bool> Function({
    required String businessId,
    required String requestedModel,
  })?
  policyEvaluatorOverride = defaultFailClosedPolicyEvaluator;

  static Uri get resolvedUri {
    final raw = gatewayUrlOverride.trim().isNotEmpty
        ? gatewayUrlOverride.trim()
        : defaultGatewayUrl;
    return Uri.parse(raw);
  }

  static Future<String?> resolveFirebaseIdToken() async {
    if (idTokenProviderOverride != null) {
      return idTokenProviderOverride!();
    }
    if (httpClientOverride != null && Firebase.apps.isEmpty) {
      return 'unit_test_mock_firebase_token';
    }
    try {
      if (Firebase.apps.isEmpty) return null;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      return await user.getIdToken();
    } catch (_) {
      return null;
    }
  }

  static Future<String?> generateText({
    required String businessId,
    required String model,
    String prompt = '',
    List<Map<String, dynamic>>? contents,
    String systemInstruction = '',
    Duration timeout = const Duration(seconds: 65),
    bool enforceTenantPolicy = true,
    String? adminPin,
    String? workspaceRole,
  }) async {
    final cleanBizId = businessId.trim();
    if (cleanBizId.isEmpty) return null;
    if (enforceTenantPolicy) {
      final evaluator = policyEvaluatorOverride;
      if (evaluator == null) {
        lastGatewayError = 'AI governance policy evaluator is not configured.';
        return null;
      }
      final allowed = await evaluator(
        businessId: cleanBizId,
        requestedModel: model,
      );
      if (!allowed) {
        lastGatewayError = 'AI governance policy denied the request.';
        return null;
      }
    }
    if (BuyerBackendConfig.enforceBuyerIsolation) {
      final targetBase = resolvedUri.replace(path: '').toString();
      final isolationErr = BuyerBackendConfig.validateForBuyerDeployment(
        overrideUrl: targetBase,
      );
      if (isolationErr != null) {
        lastGatewayError = isolationErr;
        return null;
      }
    }
    final idToken = await resolveFirebaseIdToken();
    final String primaryBearer = (idToken != null && idToken.trim().isNotEmpty)
        ? idToken.trim()
        : '';
    final String cleanRole = (workspaceRole ?? '').trim().toUpperCase();
    final String workspaceSession = cleanRole.isNotEmpty
        ? '$cleanBizId:$cleanRole'
        : '';
    if (primaryBearer.isEmpty && httpClientOverride == null) {
      lastGatewayError =
          'Authentication required: sign in with a verified cloud account.';
      return null;
    }

    final client = httpClientOverride ?? http.Client();
    final shouldClose = httpClientOverride == null;
    final requestBody = jsonEncode({
      'businessId': cleanBizId,
      'model': model,
      if (prompt.trim().isNotEmpty) 'prompt': prompt.trim(),
      if (contents != null && contents.isNotEmpty) 'contents': contents,
      if (systemInstruction.trim().isNotEmpty)
        'systemInstruction': systemInstruction.trim(),
    });
    final requestHeaders = <String, String>{
      'Content-Type': 'application/json',
      if (primaryBearer.isNotEmpty) 'Authorization': 'Bearer $primaryBearer',
      if (workspaceSession.isNotEmpty)
        'X-TMG-Workspace-Session': workspaceSession,
    };

    try {
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          final response = await client
              .post(resolvedUri, headers: requestHeaders, body: requestBody)
              .timeout(timeout);
          if (response.statusCode == 200) {
            isGatewayOnline = true;
            lastGatewayError = null;
            final decoded = jsonDecode(response.body) as Map<String, dynamic>;
            final reply = (decoded['reply'] as String?)?.trim() ?? '';
            return reply.isEmpty ? null : reply;
          }
          if (attempt == 0 &&
              (response.statusCode == 502 ||
                  response.statusCode == 503 ||
                  response.statusCode == 504)) {
            await refreshGatewayStatus();
            continue;
          }
          lastGatewayError = 'Gateway HTTP ${response.statusCode} ($model)';
          return null;
        } catch (e) {
          if (attempt == 0) {
            await refreshGatewayStatus();
            continue;
          }
          isGatewayOnline = false;
          lastGatewayError = e.toString();
          return null;
        }
      }
      return null;
    } finally {
      if (shouldClose) {
        client.close();
      }
    }
  }
}
