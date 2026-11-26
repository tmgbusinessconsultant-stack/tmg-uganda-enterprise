import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../firebase_options.dart';
import '../domain/platform_v2_models.dart';
import 'tmg_platform_v2_service.dart';

enum PaymentGatewayProvider {
  stripe('stripe', 'Stripe (Global Cards / Apple Pay / Google Pay)'),
  flutterwave('flutterwave', 'Flutterwave (Africa & International Cards)'),
  mobileMoney('mobile_money', 'Mobile Money (MTN MoMo / Airtel / M-Pesa)');

  final String code;
  final String label;
  const PaymentGatewayProvider(this.code, this.label);
}

class SubscriptionPaymentService {
  static final SubscriptionPaymentService instance = SubscriptionPaymentService.internal();
  SubscriptionPaymentService.internal();

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;

  bool get _cloudReady => DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty;

  /// Recommendation #8: Client ONLY creates a PENDING payment intent.
  /// Plan activation happens exclusively inside verified Cloud Function webhooks.
  Future<({String? error, String? paymentId})> createPendingCheckoutIntent({
    required TmgUserAccount user,
    required TmgSubscriptionPlan targetPlan,
    required PaymentGatewayProvider provider,
    required String billingCycle, // monthly | yearly
    required double displayAmount,
    required String displayCurrency,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final paymentId = '${provider.code}_${user.uid}_${nowUtc.millisecondsSinceEpoch}';
    final payload = <String, dynamic>{
      'paymentId': paymentId,
      'provider': provider.code,
      'uid': user.uid,
      'businessId': user.linkedBusinessId ?? '',
      'planId': targetPlan.planId,
      'billingCycle': billingCycle,
      'amount': displayAmount,
      'currency': displayCurrency.toUpperCase(),
      'status': 'PENDING',
      'createdAtUtc': nowUtc.toIso8601String(),
    };

    if (_cloudReady) {
      try {
        await FirebaseFirestore.instance.collection('payments').doc(paymentId).set(payload);
        listenForServerSubscriptionActivation(user.uid);
      } on Exception catch (e) {
        return (error: 'Could not initialize payment intent: $e', paymentId: null);
      }
    }
    return (error: null, paymentId: paymentId);
  }

  /// Listens to users/{uid} for server-side webhook plan activation
  void listenForServerSubscriptionActivation(String uid) {
    if (!_cloudReady || uid.isEmpty) return;
    _userSub?.cancel();
    _userSub = FirebaseFirestore.instance.collection('users').doc(uid).snapshots().listen((snap) {
      final data = snap.data();
      if (data == null) return;
      final serverPlan = (data['subscriptionPlanId'] ?? '').toString();
      final active = TmgPlatformV2Service.instance.activeUser;
      if (active != null && active.uid == uid && serverPlan.isNotEmpty && active.subscriptionPlanId != serverPlan) {
        active.subscriptionPlanId = serverPlan;
        TmgPlatformV2Service.instance.upsertPlan(TmgPlatformV2Service.instance.planById(serverPlan));
      }
    }, onError: (Object e) {
      debugPrint('Subscription listener warning: $e');
    });
  }

  void disposeListener() {
    _userSub?.cancel();
    _userSub = null;
  }
}