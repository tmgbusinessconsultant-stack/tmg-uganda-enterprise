import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../offline/tmg_store.dart';

class PlatformAdminDecision {
  final bool allowed;
  final bool hasVerifiedFirebaseSession;
  final String actorName;
  final String actorUid;
  final String? denialReason;

  const PlatformAdminDecision({
    required this.allowed,
    required this.hasVerifiedFirebaseSession,
    required this.actorName,
    required this.actorUid,
    this.denialReason,
  });
}

class PlatformAdminAccessService {
  static const Set<String> _authorizedPlatformRoles = <String>{
    'ADMIN',
    'SUPER_ADMIN',
    'PLATFORM_ADMIN',
  };

  static String _resolveVerifiedFirebaseUid() {
    try {
      if (Firebase.apps.isEmpty) return '';
      return (FirebaseAuth.instance.currentUser?.uid ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  static PlatformAdminDecision evaluate(
    TmgStore store, {
    String? overrideActorUid,
  }) {
    final role = (store.currentUserRole ?? '').trim().toUpperCase();
    if (!_authorizedPlatformRoles.contains(role)) {
      return const PlatformAdminDecision(
        allowed: false,
        hasVerifiedFirebaseSession: false,
        actorName: '',
        actorUid: '',
        denialReason: 'ACCESS DENIED — TMG PLATFORM SUPER ADMIN ONLY',
      );
    }
    final actorName = store.loggedInUserName.trim();
    // Never substitute activeBusinessId (a tenant workspace ID) as an administrator UID.
    final resolvedUid = (overrideActorUid ?? _resolveVerifiedFirebaseUid())
        .trim();
    if (actorName.isEmpty) {
      return PlatformAdminDecision(
        allowed: false,
        hasVerifiedFirebaseSession: resolvedUid.isNotEmpty,
        actorName: '',
        actorUid: resolvedUid,
        denialReason: 'Authenticated administrator identity is required for platform actions.',
      );
    }
    return PlatformAdminDecision(
      allowed: true,
      hasVerifiedFirebaseSession: resolvedUid.isNotEmpty,
      actorName: actorName,
      actorUid: resolvedUid,
    );
  }

  static String? validatePaymentApproval({
    required TmgStore store,
    required Map<String, dynamic> intent,
    String? overrideActorUid,
  }) {
    final decision = evaluate(store, overrideActorUid: overrideActorUid);
    if (!decision.allowed) {
      return decision.denialReason ?? 'Unauthorized platform administrator.';
    }
    final paymentId = (intent['paymentId'] ?? '').toString().trim();
    if (paymentId.isEmpty) {
      return 'Missing payment intent reference ID.';
    }
    final provider = (intent['provider'] ?? '').toString().trim();
    if (provider.isEmpty) {
      return 'Missing payment provider attribution.';
    }
    final currency = (intent['currency'] ?? '').toString().trim();
    if (currency.isEmpty) {
      return 'Missing transaction currency code.';
    }
    final amount = double.tryParse((intent['amount'] ?? '0').toString()) ?? 0.0;
    if (amount <= 0) {
      return 'Invalid payment amount ($amount). Provider confirmation required.';
    }
    final status = (intent['status'] ?? 'PENDING')
        .toString()
        .trim()
        .toUpperCase();
    if (status == 'VERIFIED' || status == 'ACTIVE' || status == 'REJECTED') {
      return 'Payment intent $paymentId has already been processed ($status).';
    }
    return null;
  }
}
