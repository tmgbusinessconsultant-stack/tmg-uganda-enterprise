import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../features/platform_v2/domain/platform_v2_models.dart';
import '../../features/platform_v2/services/tmg_platform_v2_service.dart';
import '../../firebase_options.dart';
import '../../models/business_model.dart';
import '../offline/tmg_store.dart';
import '../security/audit_log_service.dart';
import 'payment_provider.dart';

class SubscriptionAuditRecord {
  final String paymentId;
  final String workspaceId;
  final String planId;
  final String gateway;
  final String transactionReference;
  final double amount;
  final String currency;
  final String verifiedBy;
  final DateTime verifiedAt;

  const SubscriptionAuditRecord({
    required this.paymentId,
    required this.workspaceId,
    required this.planId,
    required this.gateway,
    required this.transactionReference,
    required this.amount,
    required this.currency,
    required this.verifiedBy,
    required this.verifiedAt,
  });

  Map<String, dynamic> toJson() => {
    'paymentId': paymentId,
    'workspaceId': workspaceId,
    'planId': planId,
    'gateway': gateway,
    'transactionReference': transactionReference,
    'amount': amount,
    'currency': currency,
    'verifiedBy': verifiedBy,
    'verifiedAt': verifiedAt.toUtc().toIso8601String(),
  };

  factory SubscriptionAuditRecord.fromJson(Map<String, dynamic> json) {
    return SubscriptionAuditRecord(
      paymentId: (json['paymentId'] ?? '').toString(),
      workspaceId: (json['workspaceId'] ?? '').toString(),
      planId: (json['planId'] ?? '').toString(),
      gateway: (json['gateway'] ?? '').toString(),
      transactionReference: (json['transactionReference'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: (json['currency'] ?? 'USD').toString(),
      verifiedBy: (json['verifiedBy'] ?? 'SYSTEM').toString(),
      verifiedAt:
          DateTime.tryParse((json['verifiedAt'] ?? '').toString()) ??
          DateTime.now().toUtc(),
    );
  }
}

class PaymentVerificationResult {
  final bool success;
  final String? error;
  final WorkspaceLifecycleState? newLifecycleState;
  final TmgSubscriptionPlan? refreshedPlan;
  final SubscriptionAuditRecord? auditRecord;

  const PaymentVerificationResult({
    required this.success,
    this.error,
    this.newLifecycleState,
    this.refreshedPlan,
    this.auditRecord,
  });
}

class PaymentVerificationService extends ChangeNotifier {
  static final PaymentVerificationService instance =
      PaymentVerificationService._();
  PaymentVerificationService._();

  static const String _auditBoxName = 'tmg_subscription_audit_v1';
  static const String _auditKey = 'records';
  static const int defaultGraceDays = 5;
  static const int archiveAfterSuspendedDays = 90;

  final List<SubscriptionAuditRecord> _auditTrail = <SubscriptionAuditRecord>[];
  bool _hydrated = false;

  List<SubscriptionAuditRecord> get auditTrail =>
      List.unmodifiable(_auditTrail);

  bool get _cloudReady =>
      DefaultFirebaseOptions.isConfigured && Firebase.apps.isNotEmpty;

  Future<void> ensureHydrated() async {
    if (_hydrated) return;
    _hydrated = true;
    try {
      final box = Hive.isBoxOpen(_auditBoxName)
          ? Hive.box(_auditBoxName)
          : await Hive.openBox(_auditBoxName);
      final raw = box.get(_auditKey);
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _auditTrail
          ..clear()
          ..addAll(
            decoded.whereType<Map>().map(
              (m) => SubscriptionAuditRecord.fromJson(
                Map<String, dynamic>.from(m),
              ),
            ),
          );
      }
    } catch (e) {
      debugPrint('PaymentVerificationService hydration warning: $e');
    }
  }

  Future<void> _persistAuditTrail() async {
    try {
      final box = Hive.isBoxOpen(_auditBoxName)
          ? Hive.box(_auditBoxName)
          : await Hive.openBox(_auditBoxName);
      await box.put(
        _auditKey,
        jsonEncode(_auditTrail.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('PaymentVerificationService persist warning: $e');
    }
    notifyListeners();
  }

  WorkspaceLifecycleState evaluateWorkspaceLifecycle(
    BusinessModel workspace, {
    DateTime? atTime,
  }) {
    final now = atTime ?? DateTime.now();
    if (workspace.lifecycleState == WorkspaceLifecycleState.archived) {
      return WorkspaceLifecycleState.archived;
    }
    if (workspace.isBlocked) {
      return WorkspaceLifecycleState.suspended;
    }
    if (workspace.isPersonal && workspace.planId == 'personal_free') {
      return WorkspaceLifecycleState.active;
    }

    final isPaidCycleValid =
        workspace.amountPaidUGX >= workspace.monthlyFeeUGX &&
        workspace.monthlyFeeUGX > 0 &&
        now.isBefore(workspace.trialEndsAt);
    if (isPaidCycleValid) {
      return WorkspaceLifecycleState.active;
    }

    if (workspace.lifecycleState == WorkspaceLifecycleState.pendingActivation &&
        workspace.hasPendingMoMo) {
      return WorkspaceLifecycleState.pendingActivation;
    }

    if (now.isBefore(workspace.trialEndsAt)) {
      return WorkspaceLifecycleState.trial;
    }

    final daysPastExpiry = now.difference(workspace.trialEndsAt).inDays;
    const graceWindow = defaultGraceDays;

    if (daysPastExpiry <= graceWindow) {
      return WorkspaceLifecycleState.expired;
    }
    if (daysPastExpiry >= archiveAfterSuspendedDays) {
      return WorkspaceLifecycleState.archived;
    }
    return WorkspaceLifecycleState.suspended;
  }

  Future<PaymentVerificationResult> processGatewayWebhook({
    required TmgStore store,
    required GlobalGatewayType gateway,
    required String eventType,
    required String paymentId,
    required String transactionReference,
    required String workspaceId,
    required String targetPlanId,
    required double amount,
    required String currency,
    bool signatureValid = false,
    int billingDays = 30,
  }) async {
    if (!signatureValid) {
      return const PaymentVerificationResult(
        success: false,
        error: 'Invalid gateway webhook signature.',
      );
    }

    final cleanEvent = eventType.trim().toLowerCase();
    final isVerifiedEvent =
        cleanEvent.contains('completed') ||
        cleanEvent.contains('succeeded') ||
        cleanEvent.contains('captured') ||
        cleanEvent.contains('verified');
    if (!isVerifiedEvent) {
      return PaymentVerificationResult(
        success: false,
        error: 'Unhandled webhook event type: $eventType',
      );
    }

    return verifyAndActivateSubscription(
      store: store,
      paymentId: paymentId,
      workspaceId: workspaceId,
      targetPlanId: targetPlanId,
      gateway: gateway.name,
      transactionReference: transactionReference,
      amount: amount,
      currency: currency,
      verifiedBy: 'WEBHOOK:${gateway.name.toUpperCase()}',
      billingDays: billingDays,
    );
  }

  Future<PaymentVerificationResult> verifyAndActivateSubscription({
    required TmgStore store,
    required String paymentId,
    required String workspaceId,
    required String targetPlanId,
    required String gateway,
    required String transactionReference,
    required double amount,
    required String currency,
    required String verifiedBy,
    int billingDays = 30,
  }) async {
    await ensureHydrated();

    final cleanPaymentId = paymentId.trim();
    final cleanRef = transactionReference.trim();
    if (cleanPaymentId.isEmpty || cleanRef.length < 3) {
      return const PaymentVerificationResult(
        success: false,
        error: 'Valid paymentId and transactionReference are required.',
      );
    }

    final existingIdx = _auditTrail.indexWhere(
      (a) => a.paymentId == cleanPaymentId,
    );
    if (existingIdx >= 0) {
      final existing = _auditTrail[existingIdx];
      return PaymentVerificationResult(
        success: true,
        newLifecycleState: WorkspaceLifecycleState.active,
        refreshedPlan: TmgPlatformV2Service.instance.planById(existing.planId),
        auditRecord: existing,
      );
    }

    final bizIdx = store.businesses.indexWhere((b) => b.id == workspaceId);
    if (bizIdx < 0) {
      return const PaymentVerificationResult(
        success: false,
        error: 'Target workspace not found.',
      );
    }

    final nowUtc = DateTime.now().toUtc();
    final biz = store.businesses[bizIdx];
    final resolvedPlan = TmgPlatformV2Service.instance.planById(targetPlanId);
    final newExpiry = nowUtc.add(Duration(days: billingDays));

    for (final p in biz.momoPayments) {
      if (p.id == cleanPaymentId || p.transactionRef == cleanRef) {
        p.status = 'VERIFIED';
        p.isVerified = true;
        p.verifiedAt = nowUtc;
      }
    }
    final updatedBiz = biz.copyWith(
      planId: resolvedPlan.planId,
      planName: '${resolvedPlan.name} (Active)',
      lifecycleState: WorkspaceLifecycleState.active,
      monthlyFeeUGX: amount > 0 ? amount : biz.monthlyFeeUGX,
      amountPaidUGX: amount > 0 ? amount : biz.monthlyFeeUGX,
      isBlocked: false,
      graceDaysRemaining: defaultGraceDays,
      trialEndsAt: newExpiry,
    );
    store.businesses[bizIdx] = updatedBiz;
    final v2 = TmgPlatformV2Service.instance;
    if (v2.activeUser != null) {
      v2.activeUser!.subscriptionPlanId = resolvedPlan.planId;
      v2.activeUser!.status = 'ACTIVE';
    }
    for (final u in v2.allUsers) {
      if (u.linkedBusinessId == workspaceId ||
          u.uid == updatedBiz.workspaceOwnerId) {
        u.subscriptionPlanId = resolvedPlan.planId;
        u.status = 'ACTIVE';
      }
    }
    final audit = SubscriptionAuditRecord(
      paymentId: cleanPaymentId,
      workspaceId: workspaceId,
      planId: resolvedPlan.planId,
      gateway: gateway,
      transactionReference: cleanRef,
      amount: amount,
      currency: currency.toUpperCase(),
      verifiedBy: verifiedBy,
      verifiedAt: nowUtc,
    );
    _auditTrail.insert(0, audit);
    await _persistAuditTrail();
    AuditLogService.record(
      actorRole: 'BILLING_AUTHORITY',
      actorName: verifiedBy,
      businessId: workspaceId,
      action: AuditEvents.businessUpdated,
      details:
          'Subscription activated: plan=${resolvedPlan.planId}, gateway=$gateway, ref=$cleanRef, amount=$amount ${currency.toUpperCase()}, expires=${newExpiry.toIso8601String()}',
    );
    if (_cloudReady) {
      try {
        await FirebaseFirestore.instance
            .collection('subscription_audits')
            .doc(cleanPaymentId)
            .set(audit.toJson(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('Cloud subscription audit sync queued: $e');
      }
    }
    store.refreshStoreListeners();
    return PaymentVerificationResult(
      success: true,
      newLifecycleState: WorkspaceLifecycleState.active,
      refreshedPlan: resolvedPlan,
      auditRecord: audit,
    );
  }
}
