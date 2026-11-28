import '../core/constants/business_types.dart';
import '../features/platform_v2/domain/platform_v2_models.dart';

class BranchModel {
  final String id;
  final String name;
  final String openTime;
  final String closeTime;
  final List<WorkerModel> workers;
  final double? latitude;
  final double? longitude;
  BranchModel({
    required this.id,
    required this.name,
    required this.openTime,
    required this.closeTime,
    required this.workers,
    this.latitude,
    this.longitude,
  });
}

class WorkerModel {
  final String id;
  final String name;
  final String branchId;
  final String pin;
  final String role;
  WorkerModel({required this.id, required this.name, required this.branchId, required this.pin, this.role = 'WORKER'});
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
  final TmgAccountType accountType;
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
  final String email;
  final String address;
  final String website;
  final String taxNumber;
  final String registrationNumber;
  final String vatNumber;
  final String fiscalYearStart;
  final String accountingMethod;
  final String? locationText;
  final double? locationLat;
  final double? locationLng;
  final String? whatsappPhone;
  final bool isOnMarketplace;
  final String? publicWebsiteUrl;

  BusinessModel({
    required this.id,
    required this.bossName,
    required this.phone,
    this.bossPin = '1234',
    this.accountType = TmgAccountType.business,
    required this.businessType,
    required this.planName,
    this.ownerUid,
    this.currencyCode = 'UGX',
    this.countryCode = 'UG',
    this.dialCode = '+256',
    this.email = '',
    this.address = '',
    this.website = '',
    this.taxNumber = '',
    this.registrationNumber = '',
    this.vatNumber = '',
    this.fiscalYearStart = 'January',
    this.accountingMethod = 'Accrual',
    this.locationText,
    this.locationLat,
    this.locationLng,
    this.whatsappPhone,
    this.isOnMarketplace = false,
    this.publicWebsiteUrl,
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

  bool get isPersonal => accountType == TmgAccountType.personal;
  bool get isBusiness => accountType == TmgAccountType.business;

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
    if (p.contains('personal')) return 0;
    if (p.contains('business') || p.contains('growth') || p.contains('starter')) return 3;
    return 999; // Enterprise / Custom
  }

  int get maxWorkersAllowed {
    final p = planName.toLowerCase();
    if (p.contains('free')) return 1;
    if (p.contains('personal')) return 1;
    if (p.contains('business') || p.contains('growth') || p.contains('starter')) return 5;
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

  Map<String, dynamic> toJson() => {
        'id': id,
        'bossName': bossName,
        'phone': phone,
        'bossPin': bossPin,
        'accountType': accountType.name,
        'businessType': businessType.index,
        'planName': planName,
        'ownerUid': ownerUid,
        'currencyCode': currencyCode,
        'countryCode': countryCode,
        'dialCode': dialCode,
        'monthlyFeeUGX': monthlyFeeUGX,
        'amountPaidUGX': amountPaidUGX,
        'isBlocked': isBlocked,
        'graceDaysRemaining': graceDaysRemaining,
        'pendingPriceNotice': pendingPriceNotice,
        'priceNoticeExpiresAt': priceNoticeExpiresAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'trialEndsAt': trialEndsAt.toIso8601String(),
        'branches': branches.map((br) => {
              'id': br.id,
              'name': br.name,
              'openTime': br.openTime,
              'closeTime': br.closeTime,
              'workers': br.workers.map((w) => {
                    'id': w.id,
                    'name': w.name,
                    'branchId': w.branchId,
                    'pin': w.pin,
                  }).toList(),
            }).toList(),
        'momoPayments': momoPayments.map((p) => {
              'id': p.id,
              'payerPhone': p.payerPhone,
              'transactionRef': p.transactionRef,
              'amountUGX': p.amountUGX,
              'submittedAt': p.submittedAt.toIso8601String(),
              'requestedPlanName': p.requestedPlanName,
              'requestedPlanFeeUGX': p.requestedPlanFeeUGX,
              'status': p.status,
              'isVerified': p.isVerified,
              'verifiedAt': p.verifiedAt?.toIso8601String(),
            }).toList(),
      };

  factory BusinessModel.fromJson(
    Map<String, dynamic> json, {
    String fallbackCurrency = 'UGX',
    String fallbackCountry = 'UG',
    String fallbackDial = '+256',
  }) {
    final typeIdx = (json['businessType'] as num?)?.toInt() ?? 0;
    final rawCurrency = (json['currencyCode'] as String?)?.trim() ?? '';
    final resolvedCurrency = rawCurrency.isNotEmpty ? rawCurrency : fallbackCurrency;
    final rawCountry = (json['countryCode'] as String?)?.trim() ?? '';
    final resolvedCountry = rawCountry.isNotEmpty ? rawCountry : fallbackCountry;
    final rawDial = (json['dialCode'] as String?)?.trim() ?? '';
    final resolvedDial = rawDial.isNotEmpty ? rawDial : fallbackDial;

    final branchList = (json['branches'] as List<dynamic>? ?? []).map((b) {
      final bm = Map<String, dynamic>.from(b as Map);
      return BranchModel(
        id: (bm['id'] ?? '').toString(),
        name: (bm['name'] ?? 'Main Branch').toString(),
        openTime: (bm['openTime'] ?? '08:00').toString(),
        closeTime: (bm['closeTime'] ?? '21:00').toString(),
        workers: (bm['workers'] as List<dynamic>? ?? []).map((w) {
          final wm = Map<String, dynamic>.from(w as Map);
          return WorkerModel(
            id: (wm['id'] ?? '').toString(),
            name: (wm['name'] ?? '').toString(),
            branchId: (wm['branchId'] ?? '').toString(),
            pin: (wm['pin'] ?? '').toString(),
            role: (wm['role'] ?? 'WORKER').toString(),
          );
        }).toList(),
      );
    }).toList();

    final paymentList = (json['momoPayments'] as List<dynamic>? ?? []).map((p) {
      final pm = Map<String, dynamic>.from(p as Map);
      return MoMoPaymentModel(
        id: (pm['id'] ?? '').toString(),
        payerPhone: (pm['payerPhone'] ?? '').toString(),
        transactionRef: (pm['transactionRef'] ?? '').toString(),
        amountUGX: (pm['amountUGX'] as num?)?.toDouble() ?? 0,
        submittedAt: DateTime.tryParse((pm['submittedAt'] ?? '').toString()) ?? DateTime.now(),
        requestedPlanName: pm['requestedPlanName'] as String?,
        requestedPlanFeeUGX: (pm['requestedPlanFeeUGX'] as num?)?.toDouble(),
        status: pm['status'] as String?,
        isVerified: (pm['isVerified'] as bool?) ?? false,
        verifiedAt: pm['verifiedAt'] != null ? DateTime.tryParse(pm['verifiedAt'].toString()) : null,
      );
    }).toList();

    return BusinessModel(
      id: (json['id'] ?? '').toString(),
      bossName: (json['bossName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      bossPin: (json['bossPin'] ?? '7492').toString(),
      accountType: TmgAccountType.fromName((json['accountType'] ?? 'business').toString()),
      businessType: BusinessType.values[typeIdx.clamp(0, BusinessType.values.length - 1)],
      planName: (json['planName'] ?? 'Free Plan').toString(),
      ownerUid: json['ownerUid'] as String?,
      currencyCode: resolvedCurrency,
      countryCode: resolvedCountry,
      dialCode: resolvedDial,
      monthlyFeeUGX: (json['monthlyFeeUGX'] as num?)?.toDouble() ?? 0,
      amountPaidUGX: (json['amountPaidUGX'] as num?)?.toDouble() ?? 0,
      isBlocked: (json['isBlocked'] as bool?) ?? false,
      graceDaysRemaining: (json['graceDaysRemaining'] as int?) ?? 3,
      pendingPriceNotice: json['pendingPriceNotice'] as String?,
      priceNoticeExpiresAt: json['priceNoticeExpiresAt'] != null
          ? DateTime.tryParse(json['priceNoticeExpiresAt'].toString())
          : null,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'].toString()) : null,
      trialEndsAt: json['trialEndsAt'] != null ? DateTime.tryParse(json['trialEndsAt'].toString()) : null,
      branches: branchList,
      momoPayments: paymentList,
    );
  }

  BusinessModel copyWith({
    String? id,
    String? bossName,
    String? phone,
    String? bossPin,
    TmgAccountType? accountType,
    BusinessType? businessType,
    String? planName,
    String? ownerUid,
    String? currencyCode,
    String? countryCode,
    String? dialCode,
    String? email,
    String? address,
    String? website,
    String? taxNumber,
    String? registrationNumber,
    String? vatNumber,
    String? fiscalYearStart,
    String? accountingMethod,
    double? monthlyFeeUGX,
    double? amountPaidUGX,
    bool? isBlocked,
    int? graceDaysRemaining,
    String? pendingPriceNotice,
    DateTime? priceNoticeExpiresAt,
    DateTime? createdAt,
    DateTime? trialEndsAt,
    List<BranchModel>? branches,
    List<MoMoPaymentModel>? momoPayments,
    String? locationText,
    double? locationLat,
    double? locationLng,
    String? whatsappPhone,
    bool? isOnMarketplace,
    String? publicWebsiteUrl,
  }) {
    return BusinessModel(
      id: id ?? this.id,
      bossName: bossName ?? this.bossName,
      phone: phone ?? this.phone,
      bossPin: bossPin ?? this.bossPin,
      accountType: accountType ?? this.accountType,
      businessType: businessType ?? this.businessType,
      planName: planName ?? this.planName,
      ownerUid: ownerUid ?? this.ownerUid,
      currencyCode: currencyCode ?? this.currencyCode,
      email: email ?? this.email,
      address: address ?? this.address,
      website: website ?? this.website,
      taxNumber: taxNumber ?? this.taxNumber,
      registrationNumber: registrationNumber ?? this.registrationNumber,
      vatNumber: vatNumber ?? this.vatNumber,
      fiscalYearStart: fiscalYearStart ?? this.fiscalYearStart,
      accountingMethod: accountingMethod ?? this.accountingMethod,
      countryCode: countryCode ?? this.countryCode,
      dialCode: dialCode ?? this.dialCode,
      monthlyFeeUGX: monthlyFeeUGX ?? this.monthlyFeeUGX,
      amountPaidUGX: amountPaidUGX ?? this.amountPaidUGX,
      isBlocked: isBlocked ?? this.isBlocked,
      graceDaysRemaining: graceDaysRemaining ?? this.graceDaysRemaining,
      pendingPriceNotice: pendingPriceNotice ?? this.pendingPriceNotice,
      priceNoticeExpiresAt: priceNoticeExpiresAt ?? this.priceNoticeExpiresAt,
      createdAt: createdAt ?? this.createdAt,
      trialEndsAt: trialEndsAt ?? this.trialEndsAt,
      branches: branches ?? this.branches,
      momoPayments: momoPayments ?? this.momoPayments,
      locationText: locationText ?? this.locationText,
      locationLat: locationLat ?? this.locationLat,
      locationLng: locationLng ?? this.locationLng,
      whatsappPhone: whatsappPhone ?? this.whatsappPhone,
      isOnMarketplace: isOnMarketplace ?? this.isOnMarketplace,
      publicWebsiteUrl: publicWebsiteUrl ?? this.publicWebsiteUrl,
    );
  }
}
