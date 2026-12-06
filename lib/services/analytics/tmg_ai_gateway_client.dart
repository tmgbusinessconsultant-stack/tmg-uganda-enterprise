import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'p3_ai_governance_rag_engine.dart';

class TmgAiGatewayClient {
  static const String defaultGatewayUrl = 'https://tmg-render-backend.onrender.com/api/ai-proxy';

  static String gatewayUrlOverride = '';
  static String? lastGatewayError;
  static http.Client? httpClientOverride;
  static Future<String?> Function()? idTokenProviderOverride;

  static Uri get resolvedUri {
    final raw = gatewayUrlOverride.trim().isNotEmpty ? gatewayUrlOverride.trim() : defaultGatewayUrl;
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
    Duration timeout = const Duration(seconds: 30),
    bool enforceTenantPolicy = false,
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
    if (idToken == null || idToken.trim().isEmpty) { lastGatewayError = 'No active Firebase ID token'; return null; }
    final client = httpClientOverride ?? http.Client();
    final shouldClose = httpClientOverride == null;
    try {
      final response = await client
          .post(
            resolvedUri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${idToken.trim()}',
            },
            body: jsonEncode({
              'businessId': cleanBizId,
              'model': model,
              if (prompt.trim().isNotEmpty) 'prompt': prompt.trim(),
              if (contents != null && contents.isNotEmpty) 'contents': contents,
              if (systemInstruction.trim().isNotEmpty) 'systemInstruction': systemInstruction.trim(),
            }),
          )
          .timeout(timeout);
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
