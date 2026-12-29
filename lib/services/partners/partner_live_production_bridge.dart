import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../models/partners/partner_withdrawal_request.dart';
import 'partner_payment_gateway_service.dart';

enum EscrowDepositGateway {
  tap('TAP', 'Tap Payments (QAR / NAPS / Cards)'),
  myFatoorah('MYFATOORAH', 'MyFatoorah GCC Checkout'),
  stripe('STRIPE', 'Stripe Global Cards & Apple Pay');

  final String code;
  final String label;
  const EscrowDepositGateway(this.code, this.label);
}

class EscrowDepositSessionResult {
  final bool ok;
  final String sessionId;
  final String gateway;
  final double amount;
  final String currencyCode;
  final String checkoutUrl;
  final String status;
  final String? error;

  const EscrowDepositSessionResult({
    required this.ok,
    required this.sessionId,
    required this.gateway,
    required this.amount,
    required this.currencyCode,
    required this.checkoutUrl,
    required this.status,
    this.error,
  });
}

class PartnerLiveProductionBridge {
  static const String defaultFunctionsBaseUrl =
      'https://tmg-render-backend.onrender.com';

  static String functionsBaseUrl = const String.fromEnvironment(
    'TMG_FUNCTIONS_BASE_URL',
    defaultValue: defaultFunctionsBaseUrl,
  );

  static http.Client httpClient = http.Client();
  static Future<String?> Function()? customIdTokenProvider;

  static Future<String?> _resolveIdToken() async {
    if (customIdTokenProvider != null) {
      return customIdTokenProvider!();
    }
    if (Firebase.apps.isEmpty) return null;
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> registerDevicePushToken({
    required String token,
    String? partnerId,
    String? businessId,
    String? platform,
    FirebaseFirestore? firestoreOverride,
  }) async {
    final cleanToken = token.trim();
    if (cleanToken.length < 10) return false;
    final db =
        firestoreOverride ??
        (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);
    if (db == null) return false;

    final docId = cleanToken.hashCode.toUnsigned(32).toRadixString(16);
    final resolvedPlatform =
        platform ?? (kIsWeb ? 'web' : defaultTargetPlatform.name);
    final nowIso = DateTime.now().toUtc().toIso8601String();

    if (partnerId != null && partnerId.trim().isNotEmpty) {
      await db.collection('partner_fcm_tokens').doc(docId).set({
        'partnerId': partnerId.trim(),
        'token': cleanToken,
        'platform': resolvedPlatform,
        'updatedAtUtc': nowIso,
      }, SetOptions(merge: true));
    }
    if (businessId != null && businessId.trim().isNotEmpty) {
      await db.collection('business_fcm_tokens').doc(docId).set({
        'businessId': businessId.trim(),
        'token': cleanToken,
        'platform': resolvedPlatform,
        'updatedAtUtc': nowIso,
      }, SetOptions(merge: true));
    }
    return true;
  }

  static void installLivePayoutExecutor({bool overwriteExisting = false}) {
    if (PartnerPaymentGatewayService.customExecutor != null &&
        !overwriteExisting) {
      return;
    }
    PartnerPaymentGatewayService.customExecutor =
        ({
          required PartnerWithdrawalRequest request,
          required PartnerPaymentRail rail,
          required String idempotencyKey,
        }) async {
          final token = await _resolveIdToken();
          if (token == null || token.isEmpty) {
            return PartnerPayoutGatewayResult(
              success: false,
              rail: rail,
              errorMessage:
                  'Sign in with Firebase Auth before disbursing live payouts.',
            );
          }

          try {
            final uri = Uri.parse('$functionsBaseUrl/executePartnerPayout');
            final response = await httpClient.post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
                'Idempotency-Key': idempotencyKey,
              },
              body: jsonEncode({
                'requestId': request.requestId,
                'partnerId': request.partnerId,
                'amount': request.amount,
                'currencyCode': request.currencyCode,
                'payoutMethod': request.payoutMethod,
                'payoutAccount': request.payoutAccount,
                'rail': rail.code,
              }),
            );

            final decoded = jsonDecode(response.body) as Map<String, dynamic>;
            if (response.statusCode == 200 && decoded['ok'] == true) {
              return PartnerPayoutGatewayResult(
                success: true,
                rail: rail,
                providerReference: decoded['referenceCode']?.toString(),
              );
            }
            return PartnerPayoutGatewayResult(
              success: false,
              rail: rail,
              errorMessage:
                  decoded['error']?.toString() ??
                  'Payout gateway HTTP ${response.statusCode}',
            );
          } catch (e) {
            return PartnerPayoutGatewayResult(
              success: false,
              rail: rail,
              errorMessage: 'Payout network error: $e',
            );
          }
        };
  }

  static Future<EscrowDepositSessionResult> createEscrowDepositSession({
    required String businessId,
    required double amount,
    String currencyCode = 'QAR',
    String? jobId,
    EscrowDepositGateway gateway = EscrowDepositGateway.tap,
    String? customerEmail,
    String? returnUrl,
    bool launchExternalCheckout = false,
  }) async {
    if (amount <= 0) {
      return EscrowDepositSessionResult(
        ok: false,
        sessionId: '',
        gateway: gateway.code,
        amount: amount,
        currencyCode: currencyCode,
        checkoutUrl: '',
        status: 'FAILED',
        error: 'Deposit amount must be greater than zero.',
      );
    }

    final token = await _resolveIdToken();
    if (token == null || token.isEmpty) {
      return EscrowDepositSessionResult(
        ok: false,
        sessionId: '',
        gateway: gateway.code,
        amount: amount,
        currencyCode: currencyCode,
        checkoutUrl: '',
        status: 'UNAUTHORIZED',
        error: 'Sign in with Firebase Auth to start a live deposit session.',
      );
    }

    try {
      final uri = Uri.parse('$functionsBaseUrl/createEscrowDepositSession');
      final response = await httpClient.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'businessId': businessId,
          'jobId': jobId ?? '',
          'amount': amount,
          'currencyCode': currencyCode.toUpperCase(),
          'gateway': gateway.code,
          'customerEmail': ?customerEmail,
          'returnUrl': ?returnUrl,
        }),
      );

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && decoded['ok'] == true) {
        final checkoutUrl = decoded['checkoutUrl']?.toString() ?? '';
        if (launchExternalCheckout && checkoutUrl.isNotEmpty) {
          final parsed = Uri.tryParse(checkoutUrl);
          if (parsed != null) {
            await launchUrl(parsed, mode: LaunchMode.externalApplication);
          }
        }
        return EscrowDepositSessionResult(
          ok: true,
          sessionId: decoded['sessionId']?.toString() ?? '',
          gateway: decoded['gateway']?.toString() ?? gateway.code,
          amount: (decoded['amount'] as num?)?.toDouble() ?? amount,
          currencyCode:
              decoded['currencyCode']?.toString() ?? currencyCode.toUpperCase(),
          checkoutUrl: checkoutUrl,
          status: decoded['status']?.toString() ?? 'PENDING',
        );
      }

      return EscrowDepositSessionResult(
        ok: false,
        sessionId: '',
        gateway: gateway.code,
        amount: amount,
        currencyCode: currencyCode,
        checkoutUrl: '',
        status: 'FAILED',
        error:
            decoded['error']?.toString() ??
            'Deposit session HTTP ${response.statusCode}',
      );
    } catch (e) {
      return EscrowDepositSessionResult(
        ok: false,
        sessionId: '',
        gateway: gateway.code,
        amount: amount,
        currencyCode: currencyCode,
        checkoutUrl: '',
        status: 'FAILED',
        error: 'Deposit network error: $e',
      );
    }
  }

  static StreamSubscription<String>? _tokenRefreshSub;
  static StreamSubscription<RemoteMessage>? _foregroundMsgSub;

  /// Phase 4A: Initializes Firebase Cloud Messaging permissions, initial token
  /// registration, token refresh listener, and foreground alert forwarding.
  static Future<void> initializeFirebaseMessaging({
    required String Function() activeBusinessIdProvider,
    String? Function()? activePartnerIdProvider,
    void Function(String title, String body, Map<String, dynamic> data)?
    onForegroundAlert,
  }) async {
    if (Firebase.apps.isEmpty) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      final initialToken = await messaging.getToken();
      if (initialToken != null && initialToken.isNotEmpty) {
        await registerDevicePushToken(
          token: initialToken,
          partnerId: activePartnerIdProvider?.call(),
          businessId: activeBusinessIdProvider(),
        );
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        unawaited(
          registerDevicePushToken(
            token: newToken,
            partnerId: activePartnerIdProvider?.call(),
            businessId: activeBusinessIdProvider(),
          ),
        );
      });

      await _foregroundMsgSub?.cancel();
      _foregroundMsgSub = FirebaseMessaging.onMessage.listen((
        RemoteMessage msg,
      ) {
        final title =
            msg.notification?.title ??
            msg.data['title']?.toString() ??
            'TMG Partner Alert';
        final body =
            msg.notification?.body ?? msg.data['body']?.toString() ?? '';
        onForegroundAlert?.call(title, body, msg.data);
      });
    } catch (_) {
      // Safe no-op on platforms/browsers where FCM is unavailable or permissions are denied
    }
  }
}
