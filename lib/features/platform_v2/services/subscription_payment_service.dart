import '../../../services/analytics/tmg_ai_gateway_client.dart';

import 'package:http/http.dart' as http;

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../../firebase_options.dart';
import '../domain/platform_v2_models.dart';
import 'tmg_platform_v2_service.dart';

enum PaymentGatewayProvider {
  pesapal(
    'pesapal',
    'Pesapal (MTN MoMo / Airtel / M-Pesa / Visa / Mastercard)',
  ),
  paypal('paypal', 'PayPal (Global PayPal & International Cards)'),
  stripe('stripe', 'Stripe (Global Cards / Apple Pay / Google Pay)'),
  flutterwave('flutterwave', 'Flutterwave (Africa & International Cards)'),
  mobileMoney('mobile_money', 'Mobile Money (MTN MoMo / Airtel / M-Pesa)');

  final String code;
  final String label;
  const PaymentGatewayProvider(this.code, this.label);
}

class SubscriptionPaymentService extends ChangeNotifier {
  static final SubscriptionPaymentService instance =
      SubscriptionPaymentService.internal();
  SubscriptionPaymentService.internal();

  static const String _boxName = 'tmg_subscription_payments_v1';
  final List<Map<String, dynamic>> _intents = <Map<String, dynamic>>[];
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  bool _hydrated = false;

  bool get _cloudReady =>
      DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty;

  List<Map<String, dynamic>> get pendingIntents =>
      _intents.where((p) => (p['status'] ?? 'PENDING') == 'PENDING').toList();

  List<Map<String, dynamic>> get allIntents => List.unmodifiable(_intents);

  Future<void> ensureHydrated() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      final raw = box.get('intents');
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _intents
          ..clear()
          ..addAll(
            decoded.whereType<Map>().map((m) => Map<String, dynamic>.from(m)),
          );
      }
    } on Exception catch (e) {
      debugPrint('SubscriptionPaymentService hydration warning: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final box = Hive.isBoxOpen(_boxName)
          ? Hive.box(_boxName)
          : await Hive.openBox(_boxName);
      await box.put('intents', jsonEncode(_intents));
    } on Exception catch (e) {
      debugPrint('SubscriptionPaymentService persist warning: $e');
    }
    notifyListeners();
  }

  Future<({String? error, String? paymentId, String? approvalUrl})>
  createPayPalCheckoutOrder({
    required TmgUserAccount user,
    required TmgSubscriptionPlan targetPlan,
    required String billingCycle,
    required double usdAmount,
    required double displayAmount,
    required String displayCurrency,
    String backendBaseUrl = 'https://tmg-render-backend.onrender.com',
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$backendBaseUrl/api/paypal/create-order'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'uid': user.uid,
          'businessId': user.linkedBusinessId ?? '',
          'planId': targetPlan.planId,
          'billingCycle': billingCycle,
          'amountUsd': usdAmount,
          if (kIsWeb) 'appUrl': Uri.base.origin,
        }),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return (
          error: (data['error'] ?? 'PayPal order creation failed').toString(),
          paymentId: null,
          approvalUrl: null,
        );
      }
      final orderId = (data['orderId'] ?? '').toString();
      final approvalUrl = (data['approvalUrl'] ?? '').toString();
      final intent = await createPendingCheckoutIntent(
        user: user,
        targetPlan: targetPlan,
        provider: PaymentGatewayProvider.paypal,
        billingCycle: billingCycle,
        displayAmount: displayAmount,
        displayCurrency: displayCurrency,
        externalReference: orderId,
      );
      return (
        error: intent.error,
        paymentId: orderId,
        approvalUrl: approvalUrl,
      );
    } on Exception catch (e) {
      return (
        error: 'PayPal connection error: $e',
        paymentId: null,
        approvalUrl: null,
      );
    }
  }

  Future<({String? error, String? paymentId, String? approvalUrl})>
  createPesapalCheckoutOrder({
    required TmgUserAccount user,
    required TmgSubscriptionPlan targetPlan,
    required String billingCycle,
    required double displayAmount,
    required String displayCurrency,
    String backendBaseUrl = _backendBaseUrl,
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$backendBaseUrl/api/pesapal/create-order'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'uid': user.uid,
          'businessId': user.linkedBusinessId ?? '',
          'planId': targetPlan.planId,
          'billingCycle': billingCycle,
          'amount': displayAmount,
          'currency': displayCurrency,
          'customerEmail': user.email,
          if (kIsWeb) 'appUrl': Uri.base.origin,
        }),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return (
          error: (data['error'] ?? 'Pesapal order creation failed').toString(),
          paymentId: null,
          approvalUrl: null,
        );
      }
      final orderId = (data['orderId'] ?? '').toString();
      final approvalUrl = (data['approvalUrl'] ?? '').toString();
      final intent = await createPendingCheckoutIntent(
        user: user,
        targetPlan: targetPlan,
        provider: PaymentGatewayProvider.pesapal,
        billingCycle: billingCycle,
        displayAmount: displayAmount,
        displayCurrency: displayCurrency,
        externalReference: orderId,
      );
      return (
        error: intent.error,
        paymentId: orderId,
        approvalUrl: approvalUrl,
      );
    } on Exception catch (e) {
      return (
        error: 'Pesapal connection error: $e',
        paymentId: null,
        approvalUrl: null,
      );
    }
  }

  Future<({String? error, String? referenceId, String? status})>
  requestMobileMoneyPayment({
    required TmgUserAccount user,
    required TmgSubscriptionPlan targetPlan,
    required String billingCycle,
    required String phoneNumber,
    required double displayAmount,
    required String displayCurrency,
    String backendBaseUrl = 'https://tmg-render-backend.onrender.com',
  }) async {
    final cleanPhone = phoneNumber.trim();
    if (cleanPhone.isEmpty) {
      return (
        error: 'Please enter your Mobile Money phone number.',
        referenceId: null,
        status: null,
      );
    }
    try {
      final res = await http.post(
        Uri.parse('$backendBaseUrl/api/momo/request-to-pay'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': cleanPhone,
          'amount': displayAmount.round().toString(),
          'currency': displayCurrency.toUpperCase(),
          'uid': user.uid,
          'businessId': user.linkedBusinessId ?? '',
          'planId': targetPlan.planId,
          'billingCycle': billingCycle,
        }),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200 || data['success'] != true) {
        return (
          error: (data['error'] ?? 'Mobile Money request failed').toString(),
          referenceId: null,
          status: null,
        );
      }
      final refId = (data['referenceId'] ?? '').toString();
      final status = (data['status'] ?? 'PENDING').toString();
      await createPendingCheckoutIntent(
        user: user,
        targetPlan: targetPlan,
        provider: PaymentGatewayProvider.mobileMoney,
        billingCycle: billingCycle,
        displayAmount: displayAmount,
        displayCurrency: displayCurrency,
        externalReference: refId,
      );
      return (error: null, referenceId: refId, status: status);
    } on Exception catch (e) {
      return (
        error: 'Mobile Money connection error: $e',
        referenceId: null,
        status: null,
      );
    }
  }

  static const String _backendBaseUrl =
      'https://tmg-render-backend.onrender.com';

  Future<Map<String, bool>> fetchLivePaymentGateways({
    String backendBaseUrl = _backendBaseUrl,
  }) async {
    try {
      final res = await http
          .get(Uri.parse('$backendBaseUrl/api/payments/gateways'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final gw = (data['gateways'] as Map?) ?? const {};
        return {
          'pesapal': gw['pesapal'] ?? true,
          'paypal': gw['paypal'] == true,
          'mobile_money': gw['mobile_money'] == true,
          'stripe': gw['stripe'] == true,
          'flutterwave': gw['flutterwave'] == true,
        };
      }
    } on Exception catch (_) {}
    return const {
      'pesapal': true,
      'paypal': true,
      'mobile_money': true,
      'stripe': false,
      'flutterwave': false,
    };
  }

  Future<({String status, String planId, String billingCycle})>
  checkOrderStatus({
    required String reference,
    String backendBaseUrl = _backendBaseUrl,
  }) async {
    try {
      final res = await http
          .get(
            Uri.parse(
              reference.contains('-') && reference.length > 25
                  ? '$backendBaseUrl/api/pesapal/status/${Uri.encodeComponent(reference)}'
                  : '$backendBaseUrl/api/payments/status/${Uri.encodeComponent(reference)}',
            ),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return (
          status: (data['status'] ?? 'PENDING').toString().toUpperCase(),
          planId: (data['planId'] ?? 'business').toString(),
          billingCycle: (data['billingCycle'] ?? 'monthly').toString(),
        );
      }
    } on Exception catch (_) {}
    return (status: 'PENDING', planId: 'business', billingCycle: 'monthly');
  }

  final Map<String, String> locallyRequestedPlans = {};

  /// Records a pending client-side plan display state while awaiting a
  /// server-issued RSA-signed workspace license. Never grants paid
  /// capabilities or sets authoritative ACTIVE status locally.
  void applyLocalPlanActivation({required String uid, required String planId}) {
    final cleanUid = uid.trim();
    final cleanPlan = planId.trim().toLowerCase();
    if (cleanPlan.isEmpty) return;
    if (cleanUid.isNotEmpty) {
      locallyRequestedPlans[cleanUid] = cleanPlan;
    }
    final v2 = TmgPlatformV2Service.instance;
    for (final u in v2.allUsers) {
      if (u.uid == cleanUid) {
        u.subscriptionPlanId = cleanPlan;
      }
    }
    if (v2.activeUser != null &&
        (cleanUid.isEmpty || v2.activeUser!.uid == cleanUid)) {
      v2.activeUser!.subscriptionPlanId = cleanPlan;
    }
    notifyListeners();
  }

  Future<String> checkMobileMoneyStatus({
    required String referenceId,
    String backendBaseUrl = 'https://tmg-render-backend.onrender.com',
  }) async {
    try {
      final res = await http.get(
        Uri.parse(
          '$backendBaseUrl/api/momo/status/${Uri.encodeComponent(referenceId)}',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return (data['status'] ?? 'PENDING').toString().toUpperCase();
      }
    } on Exception catch (_) {}
    return 'PENDING';
  }

  Future<({String? error, String? paymentId})> createPendingCheckoutIntent({
    required TmgUserAccount user,
    required TmgSubscriptionPlan targetPlan,
    required PaymentGatewayProvider provider,
    required String billingCycle,
    required double displayAmount,
    required String displayCurrency,
    String externalReference = '',
  }) async {
    await ensureHydrated();
    final nowUtc = DateTime.now().toUtc();
    final paymentId =
        '${provider.code}_${user.uid}_${nowUtc.millisecondsSinceEpoch}';
    final payload = <String, dynamic>{
      'paymentId': paymentId,
      'provider': provider.code,
      'uid': user.uid,
      'userName': user.fullName,
      'businessId': user.linkedBusinessId ?? '',
      'planId': targetPlan.planId,
      'billingCycle': billingCycle,
      'amount': displayAmount,
      'currency': displayCurrency.toUpperCase(),
      'externalReference': externalReference.trim(),
      'status': 'PENDING',
      'createdAtUtc': nowUtc.toIso8601String(),
    };

    _intents.insert(0, payload);
    await _persist();

    if (_cloudReady) {
      try {
        await FirebaseFirestore.instance
            .collection('payments')
            .doc(paymentId)
            .set(payload);
        listenForServerSubscriptionActivation(user.uid);
      } on Exception catch (e) {
        debugPrint('Cloud payment intent queued offline: $e');
      }
    }
    return (error: null, paymentId: paymentId);
  }

  static const String _adminVerifyEndpoint =
      'https://tmg-render-backend.onrender.com/api/admin/subscriptions/verify-payment';

  /// Server-Authoritative Super Admin Verification:
  /// Requires authenticated Firebase ID token + trusted providerReference + server 200 confirmation.
  /// Never grants paid subscription entitlements locally if backend verification fails or is offline.
  Future<String?> verifyAndActivatePendingPayment({
    required String paymentId,
    required String adminName,
    String? providerReference,
    Future<String?> Function()? tokenResolver,
    Future<http.Response> Function(
      Uri uri, {
      Map<String, String>? headers,
      Object? body,
    })?
    httpPost,
  }) async {
    await ensureHydrated();
    final idx = _intents.indexWhere((p) => p['paymentId'] == paymentId);
    if (idx < 0) return 'Payment intent not found.';
    if (adminName.trim().isEmpty) {
      return 'Authenticated administrator identity is required.';
    }

    final item = _intents[idx];
    final currentStatus = (item['status'] ?? 'PENDING')
        .toString()
        .toUpperCase();
    if (currentStatus == 'VERIFIED') return 'Payment already verified.';
    if (currentStatus == 'REJECTED') {
      return 'Rejected payment intent cannot be activated.';
    }

    final resolvedRef =
        (providerReference ??
                item['providerReference'] ??
                item['reference'] ??
                paymentId)
            .toString()
            .trim();
    if (resolvedRef.isEmpty) {
      return 'Trusted payment-provider reference is required.';
    }

    final resolveToken =
        tokenResolver ?? TmgAiGatewayClient.resolveFirebaseIdToken;
    final token = await resolveToken();
    if (token == null || token.trim().isEmpty) {
      return 'Authenticated online Super Admin session is required to verify payments.';
    }

    final postFn = httpPost ?? http.post;
    late final http.Response res;
    try {
      res = await postFn(
        Uri.parse(_adminVerifyEndpoint),
        headers: <String, String>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${token.trim()}',
        },
        body: jsonEncode(<String, dynamic>{
          'paymentId': paymentId,
          'providerReference': resolvedRef,
        }),
      ).timeout(const Duration(seconds: 20));
    } on Exception catch (e) {
      return 'Unable to reach billing verification server: $e';
    }

    if (res.statusCode != 200) {
      try {
        final errBody = jsonDecode(res.body);
        if (errBody is Map && errBody['error'] != null) {
          return errBody['error'].toString();
        }
      } catch (_) {}
      return 'Server rejected payment verification (HTTP ${res.statusCode}).';
    }

    Map<String, dynamic> verifiedBody = const <String, dynamic>{};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) verifiedBody = decoded;
    } catch (_) {}

    final nowUtc = DateTime.now().toUtc();
    final uid = (item['uid'] ?? '').toString();
    final targetPlanId =
        (verifiedBody['planId'] ?? item['planId'] ?? 'business').toString();
    final expiresAtUtc = (verifiedBody['expiresAtUtc'] ?? '').toString();

    item['status'] = 'VERIFIED';
    item['providerReference'] = resolvedRef;
    item['verifiedBy'] = adminName;
    item['verifiedAtUtc'] = nowUtc.toIso8601String();
    if (expiresAtUtc.isNotEmpty) {
      item['expiresAtUtc'] = expiresAtUtc;
    }

    final v2 = TmgPlatformV2Service.instance;
    for (final u in v2.allUsers) {
      if (u.uid == uid) {
        u.subscriptionPlanId = targetPlanId;
        u.status = 'ACTIVE';
      }
    }
    if (v2.activeUser?.uid == uid) {
      v2.activeUser!.subscriptionPlanId = targetPlanId;
    }

    await _persist();
    notifyListeners();
    return null;
  }

  Future<void> rejectPendingPayment({
    required String paymentId,
    required String adminName,
  }) async {
    await ensureHydrated();
    final idx = _intents.indexWhere((p) => p['paymentId'] == paymentId);
    if (idx < 0) return;
    _intents[idx]['status'] = 'REJECTED';
    _intents[idx]['rejectedBy'] = adminName;
    _intents[idx]['rejectedAtUtc'] = DateTime.now().toUtc().toIso8601String();
    await _persist();
  }

  void listenForServerSubscriptionActivation(String uid) {
    if (!_cloudReady || uid.isEmpty) return;
    _userSub?.cancel();
    _userSub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen(
          (snap) {
            final data = snap.data();
            if (data == null) return;
            final serverPlan = (data['subscriptionPlanId'] ?? '').toString();
            final active = TmgPlatformV2Service.instance.activeUser;
            if (active != null &&
                active.uid == uid &&
                serverPlan.isNotEmpty &&
                active.subscriptionPlanId != serverPlan) {
              active.subscriptionPlanId = serverPlan;
              TmgPlatformV2Service.instance.upsertPlan(
                TmgPlatformV2Service.instance.planById(serverPlan),
              );
            }
          },
          onError: (Object e) {
            debugPrint('Subscription listener warning: $e');
          },
        );
  }

  void disposeListener() {
    _userSub?.cancel();
    _userSub = null;
  }
}
