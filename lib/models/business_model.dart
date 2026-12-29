import '../core/utils/currency_service.dart';
import '../core/config/market_config.dart';
import '../core/constants/business_types.dart';
import '../features/platform_v2/domain/platform_v2_models.dart';
import '../features/platform_v2/services/tmg_platform_v2_service.dart';
import '../services/security/pin_policy_service.dart';
import '../services/security/pin_security_service.dart';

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
  final String pinHash;
  final String pinSalt;
  final int pinIterations;
  final String pinAlgorithm;
  final String role;

  WorkerModel({
    required this.id,
    required this.name,
    required this.branchId,
    this.pin = '',
    String? pinHash,
    String? pinSalt,
    this.pinIterations = PinSecurityService.testFastIterations,
    this.pinAlgorithm = PinSecurityService.defaultAlgorithm,
    this.role = 'WORKER',
  }) : pinHash = (pinHash != null && pinHash.isNotEmpty)
           ? pinHash
           : (pin.trim().isNotEmpty
                 ? PinSecurityService.createCredential(
                     pin.trim(),
                     iterations: pinIterations,
                     saltOverride: _deterministicLegacySalt(id, pin.trim()),
                   ).hash
                 : ''),
       pinSalt = (pinSalt != null && pinSalt.isNotEmpty)
           ? pinSalt
           : (pin.trim().isNotEmpty
                 ? _deterministicLegacySalt(id, pin.trim())
                 : '');

  static String _deterministicLegacySalt(String id, String pin) {
    return 'tmg_w_${id.hashCode.abs()}_${pin.length}';
  }

  factory WorkerModel.withSaltedPin({
    required String id,
    required String name,
    required String branchId,
    required String plainPin,
    String role = 'WORKER',
    int iterations = PinSecurityService.defaultIterations,
  }) {
    final cred = PinSecurityService.createCredential(
      plainPin,
      iterations: iterations,
    );
    return WorkerModel(
      id: id,
      name: name,
      branchId: branchId,
      pin: '',
      pinHash: cred.hash,
      pinSalt: cred.salt,
      pinIterations: cred.iterations,
      pinAlgorithm: cred.algorithm,
      role: role,
    );
  }

  bool verifyPin(String candidatePin) {
    final trimmedStored = pin.trim();
    if (trimmedStored.startsWith('pbkdf2:') ||
        trimmedStored.startsWith('sha256:')) {
      return PinPolicyService.verifyPin(candidatePin, trimmedStored);
    }
    return PinSecurityService.verifyPin(
      candidatePin,
      hash: pinHash,
      salt: pinSalt,
      iterations: pinIterations,
      legacyPlainPin: trimmedStored,
    );
  }
}

class MoMoPaymentModel {
  final String id;
  final String payerPhone;
  final String transactionRef;
  final double amount;
  final String currencyCode;
  final DateTime submittedAt;
  final String? requestedPlanName;
  final double? requestedPlanFee;
  String status;
  bool isVerified;
  DateTime? verifiedAt;

  MoMoPaymentModel({
    required this.id,
    required this.payerPhone,
    required this.transactionRef,
    double? amount,
    double? amountUGX,
    this.currencyCode = 'USD',
    required this.submittedAt,
    this.requestedPlanName,
    double? requestedPlanFee,
    double? requestedPlanFeeUGX,
    String? status,
    this.isVerified = false,
    this.verifiedAt,
  }) : amount = amount ?? amountUGX ?? 0.0,
       requestedPlanFee = requestedPlanFee ?? requestedPlanFeeUGX,
       status = status ?? (isVerified ? 'VERIFIED' : 'PENDING');

  double get amountUGX => amount;
  double? get requestedPlanFeeUGX => requestedPlanFee;

  MoneyAmount get amountMoney =>
      MoneyAmount(amount: amount, currencyCode: currencyCode);
  MoneyAmount? get requestedPlanFeeMoney => requestedPlanFee == null
      ? null
      : MoneyAmount(amount: requestedPlanFee!, currencyCode: currencyCode);
}

enum SellerVerificationStatus {
  pending,
  verified,
  rejected,
  suspended;

  static SellerVerificationStatus fromName(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    return SellerVerificationStatus.values.firstWhere(
      (e) => e.name == clean,
      orElse: () => SellerVerificationStatus.pending,
    );
  }
}

class BusinessModel {
  final String id;
  final String businessName;
  final String legalBusinessName;
  String get displayName => businessName;
  String get legalName => legalBusinessName;
  String get primaryCurrency => currencyCode;
  String get language => defaultLanguage;
  final String bossName;
  final String phone;
  final String bossPin;
  final String bossPinHash;
  final String bossPinSalt;
  final int bossPinIterations;
  final String bossPinAlgorithm;
  final TmgAccountType accountType;
  final BusinessType businessType;
  String planName;
  String planId;
  WorkspaceLifecycleState lifecycleState;
  String? ownerUid;
  final String workspaceOwnerId;
  final String createdBy;
  final String onboardingVersion;
  final List<WorkspaceMember> workspaceMembers;
  final String? migrationVersion;
  final DateTime? migratedAt;
  final String? migrationSource;
  double monthlyFeeUGX;
  double amountPaidUGX;
  bool isBlocked;
  final bool isDemo;
  int graceDaysRemaining;
  int? customMaxBranches;
  String? pendingPriceNotice;
  DateTime? priceNoticeExpiresAt;
  final DateTime createdAt;
  DateTime trialEndsAt;
  final List<BranchModel> branches;
  final List<MoMoPaymentModel> momoPayments;

  final String currencyCode;
  final String defaultLanguage;
  final String defaultLocale;
  final String countryCode;
  final String dialCode;
  final String timezoneId;
  final String? parentBusinessId;
  final String? entityCode;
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
  final SellerVerificationStatus verificationStatus;
  final DateTime? verifiedAtUtc;
  final String? verifiedBy;
  final String? verificationReference;

  bool get isVerifiedSeller =>
      verificationStatus == SellerVerificationStatus.verified;

  BusinessModel({
    required this.id,
    String? businessName,
    String? legalBusinessName,
    required this.bossName,
    required this.phone,
    String bossPin = '',
    String? bossPinHash,
    String? bossPinSalt,
    this.bossPinIterations = PinSecurityService.testFastIterations,
    this.bossPinAlgorithm = PinSecurityService.defaultAlgorithm,
    this.accountType = TmgAccountType.business,
    required this.businessType,
    required this.planName,
    String? planId,
    WorkspaceLifecycleState? lifecycleState,
    this.ownerUid,
    String? workspaceOwnerId,
    String? createdBy,
    this.onboardingVersion = 'v1',
    List<WorkspaceMember>? workspaceMembers,
    this.migrationVersion,
    this.migratedAt,
    this.migrationSource,
    this.currencyCode = 'USD',
    this.defaultLanguage = 'en',
    this.defaultLocale = 'en_US',
    this.countryCode = 'US',
    this.dialCode = '+1',
    String? timezoneId,
    this.parentBusinessId,
    this.entityCode,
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
    this.verificationStatus = SellerVerificationStatus.pending,
    this.verifiedAtUtc,
    this.verifiedBy,
    this.verificationReference,
    required this.monthlyFeeUGX,
    required this.amountPaidUGX,
    this.isBlocked = false,
    this.isDemo = false,
    this.graceDaysRemaining = 30,
    this.pendingPriceNotice,
    this.priceNoticeExpiresAt,
    DateTime? createdAt,
    DateTime? trialEndsAt,
    required this.branches,
    List<MoMoPaymentModel>? momoPayments,
  }) : bossPin = '',
       timezoneId = CountryTimezoneRegistry.normalizeTimezoneId(
         timezoneId,
         fallbackCountryCode: countryCode,
       ),
       businessName = (businessName != null && businessName.trim().isNotEmpty)
           ? businessName.trim()
           : bossName,
       legalBusinessName =
           (legalBusinessName != null && legalBusinessName.trim().isNotEmpty)
           ? legalBusinessName.trim()
           : ((businessName != null && businessName.trim().isNotEmpty)
                 ? businessName.trim()
                 : bossName),
       createdAt = createdAt ?? DateTime.now(),
       trialEndsAt =
           trialEndsAt ??
           DateTime.now().add(Duration(days: graceDaysRemaining)),
       momoPayments = momoPayments ?? [],
       planId = (planId != null && planId.isNotEmpty)
           ? planId
           : inferPlanIdFromName(planName, accountType: accountType),
       lifecycleState =
           lifecycleState ??
           inferLifecycleState(
             isBlocked: isBlocked,
             amountPaid: amountPaidUGX,
             monthlyFee: monthlyFeeUGX,
             trialEndsAt:
                 trialEndsAt ??
                 DateTime.now().add(Duration(days: graceDaysRemaining)),
             graceDaysRemaining: graceDaysRemaining,
           ),
       workspaceOwnerId =
           (workspaceOwnerId != null && workspaceOwnerId.isNotEmpty)
           ? workspaceOwnerId
           : (ownerUid ?? 'owner_$id'),
       createdBy = (createdBy != null && createdBy.isNotEmpty)
           ? createdBy
           : (ownerUid ?? 'owner_$id'),
       workspaceMembers =
           workspaceMembers ??
           [
             WorkspaceMember(
               memberId: 'mem_owner_$id',
               userId: (workspaceOwnerId != null && workspaceOwnerId.isNotEmpty)
                   ? workspaceOwnerId
                   : (ownerUid ?? 'owner_$id'),
               displayName: bossName,
               role: WorkspaceMemberRole.owner,
               branchIds: branches.map((b) => b.id).toList(),
               joinedAt: createdAt ?? DateTime.now(),
             ),
           ],
       bossPinHash = (bossPinHash != null && bossPinHash.isNotEmpty)
           ? bossPinHash
           : (bossPin.trim().isNotEmpty
                 ? PinSecurityService.createCredential(
                     bossPin.trim(),
                     iterations: bossPinIterations,
                     saltOverride:
                         'tmg_b_${id.hashCode.abs()}_${bossPin.trim().length}',
                   ).hash
                 : ''),
       bossPinSalt = (bossPinSalt != null && bossPinSalt.isNotEmpty)
           ? bossPinSalt
           : (bossPin.trim().isNotEmpty
                 ? 'tmg_b_${id.hashCode.abs()}_${bossPin.trim().length}'
                 : '');

  static String inferPlanIdFromName(
    String rawPlanName, {
    TmgAccountType accountType = TmgAccountType.business,
  }) {
    final clean = rawPlanName.trim().toLowerCase();
    if (accountType == TmgAccountType.personal || clean.contains('personal')) {
      return clean.contains('premium') ? 'personal_premium' : 'personal_free';
    }
    if (clean.contains('enterprise')) return 'enterprise';
    if (clean.contains('business') || clean.contains('growth')) {
      return 'business';
    }
    if (clean.contains('starter')) return 'starter';
    return 'free';
  }

  static WorkspaceLifecycleState inferLifecycleState({
    required bool isBlocked,
    required double amountPaid,
    required double monthlyFee,
    required DateTime trialEndsAt,
    required int graceDaysRemaining,
  }) {
    if (isBlocked) return WorkspaceLifecycleState.suspended;
    if (amountPaid >= monthlyFee &&
        monthlyFee > 0 &&
        DateTime.now().isBefore(trialEndsAt)) {
      return WorkspaceLifecycleState.active;
    }
    if (DateTime.now().isAfter(trialEndsAt) && graceDaysRemaining <= 0) {
      return WorkspaceLifecycleState.expired;
    }
    return WorkspaceLifecycleState.trial;
  }

  bool verifyBossPin(String candidatePin) {
    return PinSecurityService.verifyPin(
      candidatePin,
      hash: bossPinHash,
      salt: bossPinSalt,
      iterations: bossPinIterations,
      legacyPlainPin: bossPin,
    );
  }

  TmgSubscriptionPlan get resolvedPlan =>
      TmgPlatformV2Service.instance.planById(planId);
  MoneyAmount get canonicalMonthlyFee =>
      MoneyAmount(amount: monthlyFeeUGX, currencyCode: currencyCode);
  MoneyAmount get canonicalAmountPaid =>
      MoneyAmount(amount: amountPaidUGX, currencyCode: currencyCode);
  String formatUtcTimestamp(DateTime utcTimestamp) =>
      CountryTimezoneRegistry.formatUtcInTimezone(utcTimestamp, timezoneId);
  bool get isSubsidiary => (parentBusinessId ?? '').trim().isNotEmpty;
  bool get isPersonal => accountType == TmgAccountType.personal;
  bool get isBusiness => accountType == TmgAccountType.business;
  bool get hasActivePriceNotice =>
      pendingPriceNotice != null &&
      pendingPriceNotice!.isNotEmpty &&
      (priceNoticeExpiresAt == null ||
          DateTime.now().isBefore(priceNoticeExpiresAt!));
  double get balanceRemainingUGX =>
      (monthlyFeeUGX - amountPaidUGX).clamp(0, double.infinity);
  int get daysSinceRegistered =>
      DateTime.now().difference(createdAt).inDays.clamp(0, 3650);
  int get trialDaysLeft {
    final diff = trialEndsAt.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  bool get hasPendingMoMo =>
      momoPayments.any((p) => !p.isVerified && p.status != 'REJECTED');
  bool get isPaidActive =>
      !isBlocked &&
      lifecycleState != WorkspaceLifecycleState.suspended &&
      amountPaidUGX >= monthlyFeeUGX &&
      monthlyFeeUGX > 0 &&
      DateTime.now().isBefore(trialEndsAt);

  bool get isViewOnlyLocked {
    if (isBlocked || lifecycleState == WorkspaceLifecycleState.suspended) {
      return true;
    }
    if (isPaidActive) return false;
    if (lifecycleState == WorkspaceLifecycleState.active &&
        DateTime.now().isBefore(trialEndsAt)) {
      return false;
    }
    return DateTime.now().isAfter(trialEndsAt) && graceDaysRemaining <= 0;
  }

  int get maxBranchesAllowed {
    if (isPersonal) return 0;
    if (customMaxBranches != null) return customMaxBranches!;
    final ent = resolvedPlan.maxBranches;
    if (ent < 0) return 999;
    return ent;
  }

  int get maxWorkersAllowed {
    if (isPersonal) return 0;
    final ent = resolvedPlan.maxStaff;
    if (ent < 0) return 999;
    return ent;
  }

  int get maxProductsAllowed {
    if (isPersonal) return 0;
    final p = planId.toLowerCase();
    if (p == 'free') return 100;
    return 999999;
  }

  int get totalWorkerCount => branches.fold(0, (s, b) => s + b.workers.length);

  String get paymentStatusBadge {
    if (isBlocked || lifecycleState == WorkspaceLifecycleState.suspended) {
      return 'BLOCKED';
    }
    if (isPaidActive) return 'ACTIVE (${trialDaysLeft}d)';
    if (hasPendingMoMo) return 'PENDING VERIFY';
    if (isViewOnlyLocked) return 'EXPIRED';
    if (amountPaidUGX > 0) return 'PARTIAL (${trialDaysLeft}d)';
    return 'TRIAL (${trialDaysLeft}d)';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'businessName': businessName,
    'legalBusinessName': legalBusinessName,
    'bossName': bossName,
    'taxNumber': taxNumber,
    'registrationNumber': registrationNumber,
    'vatNumber': vatNumber,
    if (locationText != null) 'locationText': locationText,
    if (whatsappPhone != null) 'whatsappPhone': whatsappPhone,
    'isOnMarketplace': isOnMarketplace,
    if (publicWebsiteUrl != null) 'publicWebsiteUrl': publicWebsiteUrl,
    'verificationStatus': verificationStatus.name,
    if (verifiedAtUtc != null)
      'verifiedAtUtc': verifiedAtUtc!.toUtc().toIso8601String(),
    if (verifiedBy != null) 'verifiedBy': verifiedBy,
    if (verificationReference != null)
      'verificationReference': verificationReference,
    'phone': phone,
    'bossPinHash': bossPinHash,
    'bossPinSalt': bossPinSalt,
    'bossPinIterations': bossPinIterations,
    'bossPinAlgorithm': bossPinAlgorithm,
    'accountType': accountType.name,
    'businessType': businessType.index,
    'planName': planName,
    'planId': planId,
    'lifecycleState': lifecycleState.name,
    'ownerUid': ownerUid,
    'workspaceOwnerId': workspaceOwnerId,
    'createdBy': createdBy,
    'onboardingVersion': onboardingVersion,
    'workspaceMembers': workspaceMembers.map((m) => m.toJson()).toList(),
    'migrationVersion': migrationVersion,
    'migratedAt': migratedAt?.toIso8601String(),
    'migrationSource': migrationSource,
    'currencyCode': currencyCode,
    'defaultLanguage': defaultLanguage,
    'defaultLocale': defaultLocale,
    'countryCode': countryCode,
    'dialCode': dialCode,
    'timezoneId': timezoneId,
    if (parentBusinessId != null) 'parentBusinessId': parentBusinessId,
    if (entityCode != null) 'entityCode': entityCode,
    'monthlyFeeUGX': monthlyFeeUGX,
    'amountPaidUGX': amountPaidUGX,
    'isBlocked': isBlocked,
    'graceDaysRemaining': graceDaysRemaining,
    'pendingPriceNotice': pendingPriceNotice,
    'priceNoticeExpiresAt': priceNoticeExpiresAt?.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'trialEndsAt': trialEndsAt.toIso8601String(),
    'branches': branches
        .map(
          (br) => {
            'id': br.id,
            'name': br.name,
            'openTime': br.openTime,
            'closeTime': br.closeTime,
            'workers': br.workers
                .map(
                  (w) => {
                    'id': w.id,
                    'name': w.name,
                    'branchId': w.branchId,
                    'pinHash': w.pinHash,
                    'pinSalt': w.pinSalt,
                    'pinIterations': w.pinIterations,
                    'pinAlgorithm': w.pinAlgorithm,
                    'role': w.role,
                  },
                )
                .toList(),
          },
        )
        .toList(),
    'momoPayments': momoPayments
        .map(
          (p) => {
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
          },
        )
        .toList(),
  };

  factory BusinessModel.fromJson(
    Map<String, dynamic> json, {
    String fallbackCurrency = 'USD',
    String fallbackCountry = 'US',
    String fallbackDial = '+1',
  }) {
    final id = (json['id'] ?? '').toString();
    final typeIdx = (json['businessType'] as num?)?.toInt() ?? 0;
    final resolvedAccountType = TmgAccountType.fromName(
      (json['accountType'] ?? 'business').toString(),
    );
    final rawPlanName = (json['planName'] ?? 'Free Plan').toString();
    final rawPlanId = (json['planId'] as String?)?.trim() ?? '';
    final resolvedPlanId = rawPlanId.isNotEmpty
        ? rawPlanId
        : inferPlanIdFromName(rawPlanName, accountType: resolvedAccountType);
    final rawCurrency = (json['currencyCode'] as String?)?.trim() ?? '';
    final resolvedCurrency = rawCurrency.isNotEmpty
        ? rawCurrency
        : fallbackCurrency;
    final rawCountry = (json['countryCode'] as String?)?.trim() ?? '';
    final resolvedCountry = rawCountry.isNotEmpty
        ? rawCountry
        : fallbackCountry;
    final rawDial = (json['dialCode'] as String?)?.trim() ?? '';
    final resolvedDial = rawDial.isNotEmpty ? rawDial : fallbackDial;
    final legacyPlainBossPin = (json['bossPin'] ?? '').toString();
    final storedBossHash = (json['bossPinHash'] ?? '').toString();
    final storedBossSalt = (json['bossPinSalt'] ?? '').toString();
    final storedBossIter =
        (json['bossPinIterations'] as num?)?.toInt() ??
        PinSecurityService.testFastIterations;
    final storedBossAlgo =
        (json['bossPinAlgorithm'] ?? PinSecurityService.defaultAlgorithm)
            .toString();
    final needsMigration =
        storedBossHash.isEmpty ||
        rawPlanId.isEmpty ||
        json['lifecycleState'] == null;
    final branchList = (json['branches'] as List? ?? []).map<BranchModel>((b) {
      final bm = Map<String, dynamic>.from(b as Map);
      return BranchModel(
        id: (bm['id'] ?? '').toString(),
        name: (bm['name'] ?? 'Main Branch').toString(),
        openTime: (bm['openTime'] ?? '08:00').toString(),
        closeTime: (bm['closeTime'] ?? '21:00').toString(),
        workers: (bm['workers'] as List? ?? []).map<WorkerModel>((w) {
          final wm = Map<String, dynamic>.from(w as Map);
          return WorkerModel(
            id: (wm['id'] ?? '').toString(),
            name: (wm['name'] ?? '').toString(),
            branchId: (wm['branchId'] ?? '').toString(),
            pin: (wm['pin'] ?? '').toString(),
            pinHash: (wm['pinHash'] ?? '').toString(),
            pinSalt: (wm['pinSalt'] ?? '').toString(),
            pinIterations:
                (wm['pinIterations'] as num?)?.toInt() ??
                PinSecurityService.testFastIterations,
            pinAlgorithm:
                (wm['pinAlgorithm'] ?? PinSecurityService.defaultAlgorithm)
                    .toString(),
            role: (wm['role'] ?? 'WORKER').toString(),
          );
        }).toList(),
      );
    }).toList();
    final paymentList = (json['momoPayments'] as List? ?? [])
        .map<MoMoPaymentModel>((p) {
          final pm = Map<String, dynamic>.from(p as Map);
          return MoMoPaymentModel(
            id: (pm['id'] ?? '').toString(),
            payerPhone: (pm['payerPhone'] ?? '').toString(),
            transactionRef: (pm['transactionRef'] ?? '').toString(),
            amountUGX: (pm['amountUGX'] as num?)?.toDouble() ?? 0,
            submittedAt:
                DateTime.tryParse((pm['submittedAt'] ?? '').toString()) ??
                DateTime.now(),
            requestedPlanName: pm['requestedPlanName'] as String?,
            requestedPlanFeeUGX: (pm['requestedPlanFeeUGX'] as num?)
                ?.toDouble(),
            status: pm['status'] as String?,
            isVerified: (pm['isVerified'] as bool?) ?? false,
            verifiedAt: pm['verifiedAt'] != null
                ? DateTime.tryParse(pm['verifiedAt'].toString())
                : null,
          );
        })
        .toList();
    final memberList = (json['workspaceMembers'] as List? ?? [])
        .whereType()
        .map<WorkspaceMember>(
          (m) => WorkspaceMember.fromJson(Map<String, dynamic>.from(m)),
        )
        .toList();
    final isBlocked = (json['isBlocked'] as bool?) ?? false;
    final graceDays = (json['graceDaysRemaining'] as int?) ?? 3;
    final monthlyFee = (json['monthlyFeeUGX'] as num?)?.toDouble() ?? 0;
    final amountPaid = (json['amountPaidUGX'] as num?)?.toDouble() ?? 0;
    final createdAt = json['createdAt'] != null
        ? DateTime.tryParse(json['createdAt'].toString())
        : null;
    final trialEndsAt = json['trialEndsAt'] != null
        ? DateTime.tryParse(json['trialEndsAt'].toString())
        : null;
    final resolvedLifecycle = json['lifecycleState'] != null
        ? WorkspaceLifecycleState.fromName(json['lifecycleState'].toString())
        : inferLifecycleState(
            isBlocked: isBlocked,
            amountPaid: amountPaid,
            monthlyFee: monthlyFee,
            trialEndsAt:
                trialEndsAt ?? DateTime.now().add(Duration(days: graceDays)),
            graceDaysRemaining: graceDays,
          );
    return BusinessModel(
      id: id,
      businessName: json['businessName'] as String?,
      legalBusinessName: json['legalBusinessName'] as String?,
      bossName: (json['bossName'] ?? '').toString(),
      taxNumber: (json['taxNumber'] ?? '').toString(),
      registrationNumber: (json['registrationNumber'] ?? '').toString(),
      vatNumber: (json['vatNumber'] ?? '').toString(),
      locationText: json['locationText'] as String?,
      whatsappPhone: json['whatsappPhone'] as String?,
      isOnMarketplace: (json['isOnMarketplace'] as bool?) ?? false,
      publicWebsiteUrl: json['publicWebsiteUrl'] as String?,
      verificationStatus: SellerVerificationStatus.fromName(
        json['verificationStatus'] as String?,
      ),
      verifiedAtUtc: json['verifiedAtUtc'] != null
          ? DateTime.tryParse(json['verifiedAtUtc'].toString())
          : null,
      verifiedBy: json['verifiedBy'] as String?,
      verificationReference: json['verificationReference'] as String?,
      phone: (json['phone'] ?? '').toString(),
      bossPin: storedBossHash.isEmpty ? legacyPlainBossPin : '',
      bossPinHash: storedBossHash,
      bossPinSalt: storedBossSalt,
      bossPinIterations: storedBossIter,
      bossPinAlgorithm: storedBossAlgo,
      accountType: resolvedAccountType,
      businessType:
          BusinessType.values[typeIdx.clamp(0, BusinessType.values.length - 1)],
      planName: rawPlanName,
      planId: resolvedPlanId,
      lifecycleState: resolvedLifecycle,
      ownerUid: json['ownerUid'] as String?,
      workspaceOwnerId: json['workspaceOwnerId'] as String?,
      createdBy: json['createdBy'] as String?,
      onboardingVersion: (json['onboardingVersion'] ?? 'v1').toString(),
      workspaceMembers: memberList.isNotEmpty ? memberList : null,
      migrationVersion:
          (json['migrationVersion'] as String?) ??
          (needsMigration ? 'v2.0' : null),
      migratedAt: json['migratedAt'] != null
          ? DateTime.tryParse(json['migratedAt'].toString())
          : (needsMigration ? DateTime.now().toUtc() : null),
      migrationSource:
          (json['migrationSource'] as String?) ??
          (needsMigration ? 'hive_legacy_v1' : null),
      currencyCode: resolvedCurrency,
      defaultLanguage:
          (json['defaultLanguage'] as String?)?.trim().isNotEmpty == true
          ? (json['defaultLanguage'] as String).trim()
          : 'en',
      defaultLocale:
          (json['defaultLocale'] as String?)?.trim().isNotEmpty == true
          ? (json['defaultLocale'] as String).trim()
          : 'en_US',
      countryCode: resolvedCountry,
      dialCode: resolvedDial,
      timezoneId: CountryTimezoneRegistry.normalizeTimezoneId(
        json['timezoneId'] as String?,
        fallbackCountryCode: resolvedCountry,
      ),
      parentBusinessId: (json['parentBusinessId'] as String?)?.trim(),
      entityCode: (json['entityCode'] as String?)?.trim(),
      monthlyFeeUGX: monthlyFee,
      amountPaidUGX: amountPaid,
      isBlocked: isBlocked,
      graceDaysRemaining: graceDays,
      pendingPriceNotice: json['pendingPriceNotice'] as String?,
      priceNoticeExpiresAt: json['priceNoticeExpiresAt'] != null
          ? DateTime.tryParse(json['priceNoticeExpiresAt'].toString())
          : null,
      createdAt: createdAt,
      trialEndsAt: trialEndsAt,
      branches: branchList,
      momoPayments: paymentList,
    );
  }

  BusinessModel copyWith({
    String? id,
    String? businessName,
    String? legalBusinessName,
    String? bossName,
    SellerVerificationStatus? verificationStatus,
    DateTime? verifiedAtUtc,
    String? verifiedBy,
    String? verificationReference,
    String? phone,
    String? bossPin,
    String? bossPinHash,
    String? bossPinSalt,
    int? bossPinIterations,
    String? bossPinAlgorithm,
    TmgAccountType? accountType,
    BusinessType? businessType,
    String? planName,
    String? planId,
    WorkspaceLifecycleState? lifecycleState,
    String? ownerUid,
    String? workspaceOwnerId,
    String? createdBy,
    String? onboardingVersion,
    List<WorkspaceMember>? workspaceMembers,
    String? migrationVersion,
    DateTime? migratedAt,
    String? migrationSource,
    String? currencyCode,
    String? defaultLanguage,
    String? defaultLocale,
    String? countryCode,
    String? dialCode,
    String? timezoneId,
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
      businessName: businessName ?? this.businessName,
      legalBusinessName: legalBusinessName ?? this.legalBusinessName,
      bossName: bossName ?? this.bossName,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      verifiedAtUtc: verifiedAtUtc ?? this.verifiedAtUtc,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verificationReference:
          verificationReference ?? this.verificationReference,
      phone: phone ?? this.phone,
      bossPin: bossPin ?? '',
      bossPinHash: (bossPin != null && bossPin.trim().isNotEmpty)
          ? null
          : (bossPinHash ?? this.bossPinHash),
      bossPinSalt: (bossPin != null && bossPin.trim().isNotEmpty)
          ? null
          : (bossPinSalt ?? this.bossPinSalt),
      bossPinIterations: bossPinIterations ?? this.bossPinIterations,
      bossPinAlgorithm: bossPinAlgorithm ?? this.bossPinAlgorithm,
      accountType: accountType ?? this.accountType,
      businessType: businessType ?? this.businessType,
      planName: planName ?? this.planName,
      planId: planId ?? this.planId,
      lifecycleState: lifecycleState ?? this.lifecycleState,
      ownerUid: ownerUid ?? this.ownerUid,
      workspaceOwnerId: workspaceOwnerId ?? this.workspaceOwnerId,
      createdBy: createdBy ?? this.createdBy,
      onboardingVersion: onboardingVersion ?? this.onboardingVersion,
      workspaceMembers: workspaceMembers ?? this.workspaceMembers,
      migrationVersion: migrationVersion ?? this.migrationVersion,
      migratedAt: migratedAt ?? this.migratedAt,
      migrationSource: migrationSource ?? this.migrationSource,
      currencyCode: currencyCode ?? this.currencyCode,
      defaultLanguage: defaultLanguage ?? this.defaultLanguage,
      defaultLocale: defaultLocale ?? this.defaultLocale,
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
      timezoneId: timezoneId ?? this.timezoneId,
      parentBusinessId: parentBusinessId ?? parentBusinessId,
      entityCode: entityCode ?? entityCode,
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
