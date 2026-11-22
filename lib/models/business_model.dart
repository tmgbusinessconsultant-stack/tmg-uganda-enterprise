import '../core/constants/business_types.dart';

class BranchModel {
  final String id;
  final String name;
  final String openTime;
  final String closeTime;
  final List<WorkerModel> workers;
  BranchModel({required this.id, required this.name, required this.openTime, required this.closeTime, required this.workers});
}

class WorkerModel {
  final String id;
  final String name;
  final String branchId;
  final String pin;
  WorkerModel({required this.id, required this.name, required this.branchId, required this.pin});
}

class MoMoPaymentModel {
  final String id;
  final String payerPhone;
  final String transactionRef;
  final double amountUGX;
  final DateTime submittedAt;
  final String? requestedPlanName;
  final double? requestedPlanFeeUGX;
  String status; // 'PENDING', 'VERIFIED', 'REJECTED'
  bool isVerified;
  DateTime? verifiedAt;

  MoMoPaymentModel({
    required this.id,
    required this.payerPhone,
    required this.transactionRef,
    required this.amountUGX,
    required this.submittedAt,
    this.requestedPlanName,
    this.requestedPlanFeeUGX,
    String? status,
    this.isVerified = false,
    this.verifiedAt,
  }) : status = status ?? (isVerified ? 'VERIFIED' : 'PENDING');
}

class BusinessModel {
  final String id;
  final String bossName;
  final String phone;
  final String bossPin;
  final BusinessType businessType;
  String planName;
  String? ownerUid;
  double monthlyFeeUGX;
  double amountPaidUGX;
  bool isBlocked;
  int graceDaysRemaining;
  String? pendingPriceNotice;
  DateTime? priceNoticeExpiresAt;
  final DateTime createdAt;
  DateTime trialEndsAt;
  final List<BranchModel> branches;
  final List<MoMoPaymentModel> momoPayments;

  final String currencyCode;
  final String countryCode;
  final String dialCode;

  BusinessModel({
    required this.id,
    required this.bossName,
    required this.phone,
    this.bossPin = '1234',
    required this.businessType,
    required this.planName,
    this.ownerUid,
    this.currencyCode = 'UGX',
    this.countryCode = 'UG',
    this.dialCode = '+256',
    required this.monthlyFeeUGX,
    required this.amountPaidUGX,
    this.isBlocked = false,
    this.graceDaysRemaining = 30,
    this.pendingPriceNotice,
    this.priceNoticeExpiresAt,
    DateTime? createdAt,
    DateTime? trialEndsAt,
    required this.branches,
    List<MoMoPaymentModel>? momoPayments,
  })  : createdAt = createdAt ?? DateTime.now(),
        trialEndsAt = trialEndsAt ?? DateTime.now().add(Duration(days: graceDaysRemaining)),
        momoPayments = momoPayments ?? [];

  bool get hasActivePriceNotice => pendingPriceNotice != null && pendingPriceNotice!.isNotEmpty && (priceNoticeExpiresAt == null || DateTime.now().isBefore(priceNoticeExpiresAt!));

  double get balanceRemainingUGX => (monthlyFeeUGX - amountPaidUGX).clamp(0, double.infinity);

  int get daysSinceRegistered => DateTime.now().difference(createdAt).inDays.clamp(0, 3650);

  int get trialDaysLeft {
    final diff = trialEndsAt.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  bool get hasPendingMoMo =>
      momoPayments.any((p) => !p.isVerified && p.status != 'REJECTED');

  bool get isPaidActive =>
      !isBlocked &&
      amountPaidUGX >= monthlyFeeUGX &&
      monthlyFeeUGX > 0 &&
      DateTime.now().isBefore(trialEndsAt);

  /// View-Only Lock: When trial or paid 30-day cycle ends, data is NEVER deleted, but POS sales lock until payment
  bool get isViewOnlyLocked {
    if (isBlocked) return true;
    if (isPaidActive) return false;
    return DateTime.now().isAfter(trialEndsAt) && graceDaysRemaining <= 0;
  }

    int get maxBranchesAllowed {
    final p = planName.toLowerCase();
    if (p.contains('free')) return 1;
    if (p.contains('starter')) return 1;
    if (p.contains('business') || p.contains('growth')) return 5;
    return 999; // Enterprise / Custom
  }

  int get maxWorkersAllowed {
    final p = planName.toLowerCase();
    if (p.contains('free')) return 1;
    if (p.contains('starter')) return 3;
    if (p.contains('business') || p.contains('growth')) return 15;
    return 999; // Enterprise / Custom
  }

  int get maxProductsAllowed {
    final p = planName.toLowerCase();
    if (p.contains('free')) return 100;
    return 999999; // Unlimited on Starter, Business & Enterprise
  }

  int get totalWorkerCount => branches.fold<int>(0, (s, b) => s + b.workers.length);

  String get paymentStatusBadge {
    if (isBlocked) return 'BLOCKED';
    if (isPaidActive) return 'ACTIVE (${trialDaysLeft}d)';
    if (hasPendingMoMo) return 'PENDING VERIFY';
    if (isViewOnlyLocked) return 'EXPIRED';
    if (amountPaidUGX > 0) return 'PARTIAL (${trialDaysLeft}d)';
    return 'TRIAL (${trialDaysLeft}d)';
  }
}











