import 'dart:convert';

import 'package:http/http.dart' as http;

import '../firebase/firebase_auth_guard.dart';

typedef IdTokenSupplier = Future<String?> Function();

class CloudEnterpriseAccountResponse {
  final bool ok;
  final int statusCode;
  final bool duplicate;
  final Map<String, dynamic> data;
  final String? error;

  const CloudEnterpriseAccountResponse({
    required this.ok,
    required this.statusCode,
    this.duplicate = false,
    this.data = const <String, dynamic>{},
    this.error,
  });
}

/// Bridges client Enterprise Account & Treasury operations to the authoritative
/// Render + Firestore server ledger (`/api/accounts/*`).
abstract final class EnterpriseAccountCloudBridge {
  static http.Client? customHttpClient;
  static IdTokenSupplier? customTokenSupplier;
  static String? customBaseUrl;

  static String get _baseUrl {
    final override = customBaseUrl?.trim();
    if (override != null && override.isNotEmpty) return override;
    return const String.fromEnvironment(
      'TMG_BACKEND_BASE_URL',
      defaultValue: 'https://onrender.com',
    );
  }

  static Future<String?> _resolveToken() async {
    final supplier = customTokenSupplier;
    if (supplier != null) return supplier();
    return FirebaseAuthGuard.currentUser?.getIdToken();
  }

  static http.Client _client() => customHttpClient ?? http.Client();

  static Future<CloudEnterpriseAccountResponse> openAccount({
    required String businessId,
    required String accountId,
    required String legalOwnerName,
    required String countryCode,
    required String currencyCode,
    required String verifiedPayoutDestination,
  }) async {
    final token = await _resolveToken();
    if (token == null || token.trim().isEmpty) {
      return const CloudEnterpriseAccountResponse(
        ok: false,
        statusCode: 401,
        error: 'Verified Firebase session token required for cloud account provisioning.',
      );
    }

    final uri = Uri.parse('$_baseUrl/api/accounts/open');
    final resp = await _client().post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${token.trim()}',
      },
      body: jsonEncode({
        'businessId': businessId.trim(),
        'accountId': accountId.trim(),
        'legalOwnerName': legalOwnerName.trim(),
        'countryCode': countryCode.trim().toUpperCase(),
        'currencyCode': currencyCode.trim().toUpperCase(),
        'verifiedPayoutDestination': verifiedPayoutDestination.trim(),
      }),
    );

    final decoded = _tryDecode(resp.body);
    return CloudEnterpriseAccountResponse(
      ok: resp.statusCode >= 200 && resp.statusCode < 300,
      statusCode: resp.statusCode,
      duplicate: decoded['idempotent'] == true,
      data: decoded,
      error: decoded['error']?.toString(),
    );
  }

  static Future<CloudEnterpriseAccountResponse> recordMovement({
    required String businessId,
    required String accountId,
    required String idempotencyKey,
    required String type,
    required int amountMinor,
    required String referenceId,
    String? makerUid,
  }) async {
    final token = await _resolveToken();
    if (token == null || token.trim().isEmpty) {
      return const CloudEnterpriseAccountResponse(
        ok: false,
        statusCode: 401,
        error: 'Verified Firebase session token required for cloud ledger movement.',
      );
    }

    final uri = Uri.parse('$_baseUrl/api/accounts/movements');
    final resp = await _client().post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${token.trim()}',
      },
      body: jsonEncode({
        'businessId': businessId.trim(),
        'accountId': accountId.trim(),
        'idempotencyKey': idempotencyKey.trim(),
        'type': type.trim(),
        'amountMinor': amountMinor,
        'referenceId': referenceId.trim(),
        if (makerUid != null && makerUid.trim().isNotEmpty)
          'makerUid': makerUid.trim(),
      }),
    );

    final decoded = _tryDecode(resp.body);
    return CloudEnterpriseAccountResponse(
      ok: resp.statusCode >= 200 && resp.statusCode < 300,
      statusCode: resp.statusCode,
      duplicate: decoded['duplicate'] == true,
      data: decoded,
      error: decoded['error']?.toString(),
    );
  }

  static Future<CloudEnterpriseAccountResponse> fetchAuthoritativeBalance({
    required String businessId,
    required String accountId,
  }) async {
    final token = await _resolveToken();
    if (token == null || token.trim().isEmpty) {
      return const CloudEnterpriseAccountResponse(
        ok: false,
        statusCode: 401,
        error:
            'Verified Firebase session token required to query cloud balance.',
      );
    }

    final uri = Uri.parse(
      '$_baseUrl/api/accounts/${Uri.encodeComponent(businessId.trim())}/${Uri.encodeComponent(accountId.trim())}/balance',
    );
    final resp = await _client().get(
      uri,
      headers: {'Authorization': 'Bearer ${token.trim()}'},
    );

    final decoded = _tryDecode(resp.body);
    return CloudEnterpriseAccountResponse(
      ok: resp.statusCode >= 200 && resp.statusCode < 300,
      statusCode: resp.statusCode,
      data: decoded,
      error: decoded['error']?.toString(),
    );
  }

  static Map<String, dynamic> _tryDecode(String raw) {
    try {
      final parsed = jsonDecode(raw);
      if (parsed is Map<String, dynamic>) return parsed;
      if (parsed is Map) return Map<String, dynamic>.from(parsed);
    } catch (_) {}
    return const <String, dynamic>{};
  }
}
