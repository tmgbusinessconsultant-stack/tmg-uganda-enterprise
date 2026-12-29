enum PartnerType {
  supplier,
  deliveryRider,
  serviceProvider,
  freelancer,
  salesAgent,
}

extension PartnerTypeX on PartnerType {
  String get label {
    switch (this) {
      case PartnerType.supplier:
        return 'Supplier';
      case PartnerType.deliveryRider:
        return 'Delivery Rider';
      case PartnerType.serviceProvider:
        return 'Service Provider';
      case PartnerType.freelancer:
        return 'Freelancer';
      case PartnerType.salesAgent:
        return 'Sales Agent';
    }
  }

  String get subtitle {
    switch (this) {
      case PartnerType.supplier:
        return 'Supply stock, produce & wholesale goods to branches';
      case PartnerType.deliveryRider:
        return 'Deliver orders & branch stock via bike, moto, van or truck';
      case PartnerType.serviceProvider:
        return 'Electrician, plumber, mechanic, cleaner or IT repair';
      case PartnerType.freelancer:
        return 'Designer, photographer, accountant or consultant';
      case PartnerType.salesAgent:
        return 'Onboard clients & earn verified sales commissions';
    }
  }
}

enum PartnerVerificationStatus {
  pendingVerification,
  verified,
  suspended,
  rejected,
}

enum PartnerComplianceStatus { valid, expiringSoon, expired }

enum PartnerContractStatus { unsigned, active, expired, terminated }

class PartnerAvailability {
  final bool isOnline;
  final bool isAcceptingJobs;
  final String? availableFrom;
  final String? availableUntil;
  final int maxDailyJobs;
  final int currentActiveJobs;

  const PartnerAvailability({
    this.isOnline = true,
    this.isAcceptingJobs = true,
    this.availableFrom,
    this.availableUntil,
    this.maxDailyJobs = 10,
    this.currentActiveJobs = 0,
  });

  bool get hasCapacity => currentActiveJobs < maxDailyJobs;

  bool isAvailableAt(DateTime at) {
    if (!isOnline || !isAcceptingJobs || !hasCapacity) return false;
    final fromMins = _parseMinutes(availableFrom);
    final untilMins = _parseMinutes(availableUntil);
    if (fromMins != null && untilMins != null) {
      final currentMins = at.hour * 60 + at.minute;
      if (fromMins <= untilMins) {
        if (currentMins < fromMins || currentMins > untilMins) return false;
      } else {
        if (currentMins < fromMins && currentMins > untilMins) return false;
      }
    }
    return true;
  }

  static int? _parseMinutes(String? hhmm) {
    if (hhmm == null || hhmm.trim().isEmpty) return null;
    final parts = hhmm.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  PartnerAvailability copyWith({
    bool? isOnline,
    bool? isAcceptingJobs,
    String? availableFrom,
    String? availableUntil,
    int? maxDailyJobs,
    int? currentActiveJobs,
  }) {
    return PartnerAvailability(
      isOnline: isOnline ?? this.isOnline,
      isAcceptingJobs: isAcceptingJobs ?? this.isAcceptingJobs,
      availableFrom: availableFrom ?? this.availableFrom,
      availableUntil: availableUntil ?? this.availableUntil,
      maxDailyJobs: maxDailyJobs ?? this.maxDailyJobs,
      currentActiveJobs: currentActiveJobs ?? this.currentActiveJobs,
    );
  }

  Map<String, dynamic> toJson() => {
    'isOnline': isOnline,
    'isAcceptingJobs': isAcceptingJobs,
    'availableFrom': availableFrom,
    'availableUntil': availableUntil,
    'maxDailyJobs': maxDailyJobs,
    'currentActiveJobs': currentActiveJobs,
  };

  factory PartnerAvailability.fromJson(Map<String, dynamic> json) =>
      PartnerAvailability(
        isOnline: (json['isOnline'] as bool?) ?? true,
        isAcceptingJobs: (json['isAcceptingJobs'] as bool?) ?? true,
        availableFrom: json['availableFrom']?.toString(),
        availableUntil: json['availableUntil']?.toString(),
        maxDailyJobs: (json['maxDailyJobs'] as num?)?.toInt() ?? 10,
        currentActiveJobs: (json['currentActiveJobs'] as num?)?.toInt() ?? 0,
      );
}

class PartnerProfile {
  final String partnerId;
  final PartnerType type;
  final String fullName;
  final String phone;
  final String email;
  final String countryCode;
  final String city;
  final String currencyCode;
  final String accessPin;
  final String? firebaseUid;
  final PartnerVerificationStatus verificationStatus;
  final DateTime? verifiedAt;
  final String? verifiedBy;
  final String? verificationReference;
  final String? rejectionReason;
  final String? suspensionReason;
  final bool isBlacklisted;
  final String? blacklistReason;
  final String? nationalIdRef;
  final String? licenseOrRegRef;
  final String? vehicleType;
  final List<String> skillsOrCategories;
  final String payoutMethod;
  final String payoutAccount;
  final double? lastLat;
  final double? lastLng;
  final PartnerAvailability availability;
  final DateTime? kycExpiryDate;
  final DateTime? licenseExpiryDate;
  final DateTime? insuranceExpiryDate;
  final PartnerContractStatus contractStatus;
  final String? contractVersion;
  final DateTime? contractSignedAt;
  final DateTime? contractExpiresAt;
  final int activeJobs;
  final int weeklyJobs;
  final int monthlyJobs;
  final String? weeklyPeriodKey;
  final String? monthlyPeriodKey;
  final double trustScore;
  final int completedJobs;
  final int totalAssignedJobs;
  final int successfulDeliveries;
  final int disputesCount;
  final double averageRating;
  final double lifetimeEarnings;
  final DateTime createdAt;

  const PartnerProfile({
    required this.partnerId,
    required this.type,
    required this.fullName,
    required this.phone,
    this.email = '',
    this.countryCode = 'QA',
    this.city = '',
    this.currencyCode = 'QAR',
    this.accessPin = '0000',
    this.firebaseUid,
    this.verificationStatus = PartnerVerificationStatus.pendingVerification,
    this.verifiedAt,
    this.verifiedBy,
    this.verificationReference,
    this.rejectionReason,
    this.suspensionReason,
    this.isBlacklisted = false,
    this.blacklistReason,
    this.nationalIdRef,
    this.licenseOrRegRef,
    this.vehicleType,
    this.skillsOrCategories = const [],
    this.payoutMethod = 'Mobile Money',
    this.payoutAccount = '',
    this.lastLat,
    this.lastLng,
    this.availability = const PartnerAvailability(),
    this.kycExpiryDate,
    this.licenseExpiryDate,
    this.insuranceExpiryDate,
    this.contractStatus = PartnerContractStatus.unsigned,
    this.contractVersion,
    this.contractSignedAt,
    this.contractExpiresAt,
    this.activeJobs = 0,
    this.weeklyJobs = 0,
    this.monthlyJobs = 0,
    this.weeklyPeriodKey,
    this.monthlyPeriodKey,
    this.trustScore = 50.0,
    this.completedJobs = 0,
    this.totalAssignedJobs = 0,
    this.successfulDeliveries = 0,
    this.disputesCount = 0,
    this.averageRating = 5.0,
    this.lifetimeEarnings = 0.0,
    required this.createdAt,
  });

  bool get isVerified =>
      verificationStatus == PartnerVerificationStatus.verified &&
      !isBlacklisted;

  PartnerComplianceStatus complianceStatusAt(DateTime now) {
    final dates = [
      kycExpiryDate,
      licenseExpiryDate,
      insuranceExpiryDate,
    ].whereType<DateTime>().toList();
    if (dates.isEmpty) return PartnerComplianceStatus.valid;
    for (final d in dates) {
      if (!d.isAfter(now)) return PartnerComplianceStatus.expired;
    }
    final warnCutoff = now.add(const Duration(days: 30));
    for (final d in dates) {
      if (!d.isAfter(warnCutoff)) return PartnerComplianceStatus.expiringSoon;
    }
    return PartnerComplianceStatus.valid;
  }

  bool isContractBlockedAt(DateTime now) {
    if (contractStatus == PartnerContractStatus.terminated ||
        contractStatus == PartnerContractStatus.expired) {
      return true;
    }
    if (contractExpiresAt != null && !contractExpiresAt!.isAfter(now)) {
      return true;
    }
    return false;
  }

  bool isDispatchEligibleAt(DateTime now) {
    if (!isVerified || isBlacklisted) return false;
    if (complianceStatusAt(now) == PartnerComplianceStatus.expired) {
      return false;
    }
    if (isContractBlockedAt(now)) return false;
    if (!availability.isAvailableAt(now)) return false;
    return true;
  }

  PartnerProfile copyWith({
    PartnerType? type,
    String? fullName,
    String? phone,
    String? email,
    String? countryCode,
    String? city,
    String? currencyCode,
    String? accessPin,
    String? firebaseUid,
    PartnerVerificationStatus? verificationStatus,
    DateTime? verifiedAt,
    String? verifiedBy,
    String? verificationReference,
    String? rejectionReason,
    String? suspensionReason,
    bool? isBlacklisted,
    String? blacklistReason,
    String? nationalIdRef,
    String? licenseOrRegRef,
    String? vehicleType,
    List<String>? skillsOrCategories,
    String? payoutMethod,
    String? payoutAccount,
    double? lastLat,
    double? lastLng,
    PartnerAvailability? availability,
    DateTime? kycExpiryDate,
    DateTime? licenseExpiryDate,
    DateTime? insuranceExpiryDate,
    PartnerContractStatus? contractStatus,
    String? contractVersion,
    DateTime? contractSignedAt,
    DateTime? contractExpiresAt,
    int? activeJobs,
    int? weeklyJobs,
    int? monthlyJobs,
    String? weeklyPeriodKey,
    String? monthlyPeriodKey,
    double? trustScore,
    int? completedJobs,
    int? totalAssignedJobs,
    int? successfulDeliveries,
    int? disputesCount,
    double? averageRating,
    double? lifetimeEarnings,
  }) {
    return PartnerProfile(
      partnerId: partnerId,
      type: type ?? this.type,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      countryCode: countryCode ?? this.countryCode,
      city: city ?? this.city,
      currencyCode: currencyCode ?? this.currencyCode,
      accessPin: accessPin ?? this.accessPin,
      firebaseUid: firebaseUid ?? this.firebaseUid,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      verificationReference:
          verificationReference ?? this.verificationReference,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      suspensionReason: suspensionReason ?? this.suspensionReason,
      isBlacklisted: isBlacklisted ?? this.isBlacklisted,
      blacklistReason: blacklistReason ?? this.blacklistReason,
      nationalIdRef: nationalIdRef ?? this.nationalIdRef,
      licenseOrRegRef: licenseOrRegRef ?? this.licenseOrRegRef,
      vehicleType: vehicleType ?? this.vehicleType,
      skillsOrCategories: skillsOrCategories ?? this.skillsOrCategories,
      payoutMethod: payoutMethod ?? this.payoutMethod,
      payoutAccount: payoutAccount ?? this.payoutAccount,
      lastLat: lastLat ?? this.lastLat,
      lastLng: lastLng ?? this.lastLng,
      availability: availability ?? this.availability,
      kycExpiryDate: kycExpiryDate ?? this.kycExpiryDate,
      licenseExpiryDate: licenseExpiryDate ?? this.licenseExpiryDate,
      insuranceExpiryDate: insuranceExpiryDate ?? this.insuranceExpiryDate,
      contractStatus: contractStatus ?? this.contractStatus,
      contractVersion: contractVersion ?? this.contractVersion,
      contractSignedAt: contractSignedAt ?? this.contractSignedAt,
      contractExpiresAt: contractExpiresAt ?? this.contractExpiresAt,
      activeJobs: activeJobs ?? this.activeJobs,
      weeklyJobs: weeklyJobs ?? this.weeklyJobs,
      monthlyJobs: monthlyJobs ?? this.monthlyJobs,
      weeklyPeriodKey: weeklyPeriodKey ?? this.weeklyPeriodKey,
      monthlyPeriodKey: monthlyPeriodKey ?? this.monthlyPeriodKey,
      trustScore: trustScore ?? this.trustScore,
      completedJobs: completedJobs ?? this.completedJobs,
      totalAssignedJobs: totalAssignedJobs ?? this.totalAssignedJobs,
      successfulDeliveries: successfulDeliveries ?? this.successfulDeliveries,
      disputesCount: disputesCount ?? this.disputesCount,
      averageRating: averageRating ?? this.averageRating,
      lifetimeEarnings: lifetimeEarnings ?? this.lifetimeEarnings,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'partnerId': partnerId,
    'type': type.name,
    'fullName': fullName,
    'phone': phone,
    'email': email,
    'countryCode': countryCode,
    'city': city,
    'currencyCode': currencyCode,
    'accessPin': accessPin,
    'firebaseUid': firebaseUid,
    'verificationStatus': verificationStatus.name,
    'verifiedAt': verifiedAt?.toIso8601String(),
    'verifiedBy': verifiedBy,
    'verificationReference': verificationReference,
    'rejectionReason': rejectionReason,
    'suspensionReason': suspensionReason,
    'isBlacklisted': isBlacklisted,
    'blacklistReason': blacklistReason,
    'nationalIdRef': nationalIdRef,
    'licenseOrRegRef': licenseOrRegRef,
    'vehicleType': vehicleType,
    'skillsOrCategories': skillsOrCategories,
    'payoutMethod': payoutMethod,
    'payoutAccount': payoutAccount,
    'lastLat': lastLat,
    'lastLng': lastLng,
    'availability': availability.toJson(),
    'kycExpiryDate': kycExpiryDate?.toIso8601String(),
    'licenseExpiryDate': licenseExpiryDate?.toIso8601String(),
    'insuranceExpiryDate': insuranceExpiryDate?.toIso8601String(),
    'contractStatus': contractStatus.name,
    'contractVersion': contractVersion,
    'contractSignedAt': contractSignedAt?.toIso8601String(),
    'contractExpiresAt': contractExpiresAt?.toIso8601String(),
    'activeJobs': activeJobs,
    'weeklyJobs': weeklyJobs,
    'monthlyJobs': monthlyJobs,
    'weeklyPeriodKey': weeklyPeriodKey,
    'monthlyPeriodKey': monthlyPeriodKey,
    'trustScore': trustScore,
    'completedJobs': completedJobs,
    'totalAssignedJobs': totalAssignedJobs,
    'successfulDeliveries': successfulDeliveries,
    'disputesCount': disputesCount,
    'averageRating': averageRating,
    'lifetimeEarnings': lifetimeEarnings,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PartnerProfile.fromJson(Map<String, dynamic> json) {
    final typeName = (json['type'] ?? PartnerType.deliveryRider.name)
        .toString();
    final statusName =
        (json['verificationStatus'] ??
                PartnerVerificationStatus.pendingVerification.name)
            .toString();
    final contractName =
        (json['contractStatus'] ?? PartnerContractStatus.unsigned.name)
            .toString();
    final rawAvail = json['availability'];
    return PartnerProfile(
      partnerId: (json['partnerId'] ?? '').toString(),
      type: PartnerType.values.firstWhere(
        (e) => e.name == typeName,
        orElse: () => PartnerType.deliveryRider,
      ),
      fullName: (json['fullName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      countryCode: (json['countryCode'] ?? 'QA').toString(),
      city: (json['city'] ?? '').toString(),
      currencyCode: (json['currencyCode'] ?? 'QAR').toString(),
      accessPin: (json['accessPin'] ?? '0000').toString(),
      verificationStatus: PartnerVerificationStatus.values.firstWhere(
        (e) => e.name == statusName,
        orElse: () => PartnerVerificationStatus.pendingVerification,
      ),
      verifiedAt: json['verifiedAt'] != null
          ? DateTime.tryParse(json['verifiedAt'].toString())
          : null,
      verifiedBy: json['verifiedBy']?.toString(),
      verificationReference: json['verificationReference']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      suspensionReason: json['suspensionReason']?.toString(),
      isBlacklisted: (json['isBlacklisted'] as bool?) ?? false,
      blacklistReason: json['blacklistReason']?.toString(),
      nationalIdRef: json['nationalIdRef']?.toString(),
      licenseOrRegRef: json['licenseOrRegRef']?.toString(),
      vehicleType: json['vehicleType']?.toString(),
      skillsOrCategories: (json['skillsOrCategories'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      payoutMethod: (json['payoutMethod'] ?? 'Mobile Money').toString(),
      payoutAccount: (json['payoutAccount'] ?? '').toString(),
      lastLat: (json['lastLat'] as num?)?.toDouble(),
      lastLng: (json['lastLng'] as num?)?.toDouble(),
      availability: rawAvail is Map
          ? PartnerAvailability.fromJson(Map<String, dynamic>.from(rawAvail))
          : const PartnerAvailability(),
      kycExpiryDate: json['kycExpiryDate'] != null
          ? DateTime.tryParse(json['kycExpiryDate'].toString())
          : null,
      licenseExpiryDate: json['licenseExpiryDate'] != null
          ? DateTime.tryParse(json['licenseExpiryDate'].toString())
          : null,
      insuranceExpiryDate: json['insuranceExpiryDate'] != null
          ? DateTime.tryParse(json['insuranceExpiryDate'].toString())
          : null,
      contractStatus: PartnerContractStatus.values.firstWhere(
        (e) => e.name == contractName,
        orElse: () => PartnerContractStatus.unsigned,
      ),
      contractVersion: json['contractVersion']?.toString(),
      contractSignedAt: json['contractSignedAt'] != null
          ? DateTime.tryParse(json['contractSignedAt'].toString())
          : null,
      contractExpiresAt: json['contractExpiresAt'] != null
          ? DateTime.tryParse(json['contractExpiresAt'].toString())
          : null,
      activeJobs: (json['activeJobs'] as num?)?.toInt() ?? 0,
      weeklyJobs: (json['weeklyJobs'] as num?)?.toInt() ?? 0,
      monthlyJobs: (json['monthlyJobs'] as num?)?.toInt() ?? 0,
      weeklyPeriodKey: json['weeklyPeriodKey']?.toString(),
      monthlyPeriodKey: json['monthlyPeriodKey']?.toString(),
      trustScore: (json['trustScore'] as num?)?.toDouble() ?? 50.0,
      completedJobs: (json['completedJobs'] as num?)?.toInt() ?? 0,
      totalAssignedJobs: (json['totalAssignedJobs'] as num?)?.toInt() ?? 0,
      successfulDeliveries:
          (json['successfulDeliveries'] as num?)?.toInt() ?? 0,
      disputesCount: (json['disputesCount'] as num?)?.toInt() ?? 0,
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 5.0,
      lifetimeEarnings: (json['lifetimeEarnings'] as num?)?.toDouble() ?? 0.0,
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}
