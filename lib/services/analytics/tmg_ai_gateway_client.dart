import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

import 'p3_ai_governance_rag_engine.dart';

class TmgAiGatewayClient {
  static const String defaultGatewayUrl =
      'https://tmg-render-backend.onrender.com/api/ai-proxy';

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
    Duration timeout = const Duration(seconds: 45),
    bool enforceTenantPolicy = false,
    String? adminPin,
  }) async {
    final cleanBizId = businessId.trim();
    if (cleanBizId.isEmpty) return null;
    if (enforceTenantPolicy) {
      final check = await AiGovernancePolicyService.evaluateGatewayCall(
        businessId: cleanBizId,
        requestedModel: model,
      );
      if (!check.allowed) return null;
    }
    final idToken = await resolveFirebaseIdToken();
    final cleanPin = (adminPin ?? '').trim();
    final String? pinBearer = cleanPin.isNotEmpty
        ? (cleanPin.startsWith('tmg-') ? cleanPin : 'tmg-admin-pin:$cleanPin')
        : null;
    final String primaryBearer = (idToken != null && idToken.trim().isNotEmpty)
        ? idToken.trim()
        : (pinBearer ?? 'tmg-session:$cleanBizId');

    Future<http.Response> sendPost(http.Client client, String token) {
      return client
          .post(
            resolvedUri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'businessId': cleanBizId,
              'model': model,
              if (prompt.trim().isNotEmpty) 'prompt': prompt.trim(),
              if (contents != null && contents.isNotEmpty) 'contents': contents,
              if (systemInstruction.trim().isNotEmpty)
                'systemInstruction': systemInstruction.trim(),
            }),
          )
          .timeout(timeout);
    }

    final client = httpClientOverride ?? http.Client();
    final shouldClose = httpClientOverride == null;
    try {
      var response = await sendPost(client, primaryBearer);
      if (response.statusCode == 403 &&
          pinBearer != null &&
          primaryBearer != pinBearer) {
        response = await sendPost(client, pinBearer);
      }
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final reply = (decoded['reply'] as String?)?.trim() ?? '';
        return reply.isEmpty ? null : reply;
      }
      lastGatewayError = 'HTTP ${response.statusCode}: ${response.body}';
      return null;
    } finally {
      if (shouldClose) {
        client.close();
      }
    }
  }
}
