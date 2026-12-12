import 'dart:convert';

import 'package:http/http.dart' as http;

import 'firebase_auth_guard.dart';

class FirebaseTenantProvisioningException implements Exception {
  final String message;

  const FirebaseTenantProvisioningException(this.message);

  @override
  String toString() => message;
}

class FirebaseTenantProvisioningService {
  static const _functionsBaseUrl = String.fromEnvironment(
    'TMG_FUNCTIONS_BASE_URL',
    defaultValue: 'https://tmg-render-backend.onrender.com',
  );

  static bool get isEndpointConfigured => _functionsBaseUrl.trim().isNotEmpty;

  static Future<void> provisionNewTenantOwner({
    required String businessId,
    required String displayName,
    required String phone,
  }) async {
    if (!FirebaseAuthGuard.hasVerifiedEmailIdentity) {
      throw const FirebaseTenantProvisioningException(
        'A verified email identity is required for cloud tenant setup.',
      );
    }
    if (_functionsBaseUrl.trim().isEmpty) {
      throw const FirebaseTenantProvisioningException(
        'Cloud provisioning is not configured in this app build. The workspace remains local/offline.',
      );
    }

    final baseUri = Uri.tryParse(_functionsBaseUrl.trim());
    if (baseUri == null ||
        !baseUri.hasAuthority ||
        baseUri.hasQuery ||
        baseUri.hasFragment ||
        (baseUri.scheme != 'https' && baseUri.scheme != 'http') ||
        (baseUri.scheme == 'http' &&
            !const {'localhost', '127.0.0.1'}.contains(baseUri.host))) {
      throw const FirebaseTenantProvisioningException(
        'Cloud provisioning endpoint configuration is invalid.',
      );
    }
    final endpoint = Uri.parse(
      '${baseUri.toString().replaceFirst(RegExp(r'/+$'), '')}/provisionTenantOwner',
    );
    final user = FirebaseAuthGuard.currentUser;
    final token = await user?.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw const FirebaseTenantProvisioningException(
        'Could not obtain a Firebase identity token.',
      );
    }

    final response = await http.post(
      endpoint,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'businessId': businessId,
        'displayName': displayName,
        'phone': phone,
      }),
    );
    if (response.statusCode == 201) return;

    String message = 'Cloud tenant provisioning failed.';
    try {
      final payload = jsonDecode(response.body);
      if (payload is Map && payload['error'] is String) {
        message = payload['error'] as String;
      }
    } on FormatException {
      message = 'Cloud tenant provisioning returned an invalid response.';
    }
    throw FirebaseTenantProvisioningException(message);
  }
}
