enum CompanyVerificationStatus { pendingReview, verified, suspended, rejected }

enum CompanyDeliveryDispatchStatus {
  acceptedByCompany,
  driverAssigned,
  pickedUp,
  delivered,
  cancelled,
}

class DeliveryCompanyProfile {
  final String companyId;
  final String companyName;
  final String registrationNumber;
  final String adminName;
  final String adminPhone;
  final String adminPinHash;
  final String adminPinSalt;
  final String countryCode;
  final String city;
  final String currencyCode;
  final CompanyVerificationStatus verificationStatus;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final String? suspensionReason;
  final double driverCommissionPercent;
  final double totalCompanyRevenue;
  final double totalDriverPayouts;
  final int completedDeliveries;
  final DateTime createdAt;

  const DeliveryCompanyProfile({
    required this.companyId,
    required this.companyName,
    this.registrationNumber = '',
    required this.adminName,
    required this.adminPhone,
    required this.adminPinHash,
    required this.adminPinSalt,
    this.countryCode = 'UG',
    this.city = 'Kampala',
    this.currencyCode = 'UGX',
    this.verificationStatus = CompanyVerificationStatus.pendingReview,
    this.verifiedBy,
    this.verifiedAt,
    this.suspensionReason,
    this.driverCommissionPercent = 70.0,
    this.totalCompanyRevenue = 0.0,
    this.totalDriverPayouts = 0.0,
    this.completedDeliveries = 0,
    required this.createdAt,
  });

  bool get isVerified =>
      verificationStatus == CompanyVerificationStatus.verified;

  bool get isSuspended =>
      verificationStatus == CompanyVerificationStatus.suspended;

  DeliveryCompanyProfile copyWith({
    CompanyVerificationStatus? verificationStatus,
    String? verifiedBy,
    DateTime? verifiedAt,
    String? suspensionReason,
    double? driverCommissionPercent,
    double? totalCompanyRevenue,
    double? totalDriverPayouts,
    int? completedDeliveries,
  }) => DeliveryCompanyProfile(
    companyId: companyId,
    companyName: companyName,
    registrationNumber: registrationNumber,
    adminName: adminName,
    adminPhone: adminPhone,
    adminPinHash: adminPinHash,
    adminPinSalt: adminPinSalt,
    countryCode: countryCode,
    city: city,
    currencyCode: currencyCode,
    verificationStatus: verificationStatus ?? this.verificationStatus,
    verifiedBy: verifiedBy ?? this.verifiedBy,
    verifiedAt: verifiedAt ?? this.verifiedAt,
    suspensionReason: suspensionReason ?? this.suspensionReason,
    driverCommissionPercent:
        driverCommissionPercent ?? this.driverCommissionPercent,
    totalCompanyRevenue: totalCompanyRevenue ?? this.totalCompanyRevenue,
    totalDriverPayouts: totalDriverPayouts ?? this.totalDriverPayouts,
    completedDeliveries: completedDeliveries ?? this.completedDeliveries,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'companyId': companyId,
    'companyName': companyName,
    'registrationNumber': registrationNumber,
    'adminName': adminName,
    'adminPhone': adminPhone,
    'adminPinHash': adminPinHash,
    'adminPinSalt': adminPinSalt,
    'countryCode': countryCode,
    'city': city,
    'currencyCode': currencyCode,
    'verificationStatus': verificationStatus.name,
    'verifiedBy': ?verifiedBy,
    'verifiedAt': ?verifiedAt?.toIso8601String(),
    'suspensionReason': ?suspensionReason,
    'driverCommissionPercent': driverCommissionPercent,
    'totalCompanyRevenue': totalCompanyRevenue,
    'totalDriverPayouts': totalDriverPayouts,
    'completedDeliveries': completedDeliveries,
    'createdAt': createdAt.toIso8601String(),
  };

  factory DeliveryCompanyProfile.fromJson(Map<String, dynamic> m) {
    final statusRaw = (m['verificationStatus'] ?? '').toString();
    final status = CompanyVerificationStatus.values.firstWhere(
      (e) => e.name == statusRaw,
      orElse: () => (m['isVerified'] == true)
          ? CompanyVerificationStatus.verified
          : CompanyVerificationStatus.pendingReview,
    );
    return DeliveryCompanyProfile(
      companyId: (m['companyId'] ?? '').toString(),
      companyName: (m['companyName'] ?? '').toString(),
      registrationNumber: (m['registrationNumber'] ?? '').toString(),
      adminName: (m['adminName'] ?? '').toString(),
      adminPhone: (m['adminPhone'] ?? '').toString(),
      adminPinHash: (m['adminPinHash'] ?? '').toString(),
      adminPinSalt: (m['adminPinSalt'] ?? '').toString(),
      countryCode: (m['countryCode'] ?? 'UG').toString(),
      city: (m['city'] ?? 'Kampala').toString(),
      currencyCode: (m['currencyCode'] ?? 'UGX').toString(),
      verificationStatus: status,
      verifiedBy: m['verifiedBy']?.toString(),
      verifiedAt: m['verifiedAt'] != null
          ? DateTime.tryParse(m['verifiedAt'].toString())
          : null,
      suspensionReason: m['suspensionReason']?.toString(),
      driverCommissionPercent:
          (m['driverCommissionPercent'] as num?)?.toDouble() ?? 70.0,
      totalCompanyRevenue:
          (m['totalCompanyRevenue'] as num?)?.toDouble() ?? 0.0,
      totalDriverPayouts: (m['totalDriverPayouts'] as num?)?.toDouble() ?? 0.0,
      completedDeliveries: (m['completedDeliveries'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse((m['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class FleetVehicleRecord {
  final String vehicleId;
  final String companyId;
  final String plateNumber;
  final String vehicleType;
  final bool isActive;

  const FleetVehicleRecord({
    required this.vehicleId,
    required this.companyId,
    required this.plateNumber,
    required this.vehicleType,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
    'vehicleId': vehicleId,
    'companyId': companyId,
    'plateNumber': plateNumber,
    'vehicleType': vehicleType,
    'isActive': isActive,
  };

  factory FleetVehicleRecord.fromJson(Map<String, dynamic> m) =>
      FleetVehicleRecord(
        vehicleId: (m['vehicleId'] ?? '').toString(),
        companyId: (m['companyId'] ?? '').toString(),
        plateNumber: (m['plateNumber'] ?? '').toString(),
        vehicleType: (m['vehicleType'] ?? 'Motorbike').toString(),
        isActive: (m['isActive'] as bool?) ?? true,
      );
}

class CompanyDriverAccount {
  final String driverId;
  final String companyId;
  final String fullName;
  final String phone;
  final String licenseNumber;
  final String driverPinHash;
  final String driverPinSalt;
  final String? assignedVehicleId;
  final bool isActive;
  final int activeDispatches;
  final double earnedBalance;
  final double? lastLat;
  final double? lastLng;

  const CompanyDriverAccount({
    required this.driverId,
    required this.companyId,
    required this.fullName,
    required this.phone,
    required this.licenseNumber,
    this.driverPinHash = '',
    this.driverPinSalt = '',
    this.assignedVehicleId,
    this.isActive = true,
    this.activeDispatches = 0,
    this.earnedBalance = 0.0,
    this.lastLat,
    this.lastLng,
  });

  CompanyDriverAccount copyWith({
    String? assignedVehicleId,
    bool? isActive,
    int? activeDispatches,
    double? earnedBalance,
    double? lastLat,
    double? lastLng,
  }) => CompanyDriverAccount(
    driverId: driverId,
    companyId: companyId,
    fullName: fullName,
    phone: phone,
    licenseNumber: licenseNumber,
    driverPinHash: driverPinHash,
    driverPinSalt: driverPinSalt,
    assignedVehicleId: assignedVehicleId ?? this.assignedVehicleId,
    isActive: isActive ?? this.isActive,
    activeDispatches: activeDispatches ?? this.activeDispatches,
    earnedBalance: earnedBalance ?? this.earnedBalance,
    lastLat: lastLat ?? this.lastLat,
    lastLng: lastLng ?? this.lastLng,
  );

  Map<String, dynamic> toJson() => {
    'driverId': driverId,
    'companyId': companyId,
    'fullName': fullName,
    'phone': phone,
    'licenseNumber': licenseNumber,
    'driverPinHash': driverPinHash,
    'driverPinSalt': driverPinSalt,
    'assignedVehicleId': ?assignedVehicleId,
    'isActive': isActive,
    'activeDispatches': activeDispatches,
    'earnedBalance': earnedBalance,
    'lastLat': ?lastLat,
    'lastLng': ?lastLng,
  };

  factory CompanyDriverAccount.fromJson(Map<String, dynamic> m) =>
      CompanyDriverAccount(
        driverId: (m['driverId'] ?? '').toString(),
        companyId: (m['companyId'] ?? '').toString(),
        fullName: (m['fullName'] ?? '').toString(),
        phone: (m['phone'] ?? '').toString(),
        licenseNumber: (m['licenseNumber'] ?? '').toString(),
        driverPinHash: (m['driverPinHash'] ?? '').toString(),
        driverPinSalt: (m['driverPinSalt'] ?? '').toString(),
        assignedVehicleId: m['assignedVehicleId']?.toString(),
        isActive: (m['isActive'] as bool?) ?? true,
        activeDispatches: (m['activeDispatches'] as num?)?.toInt() ?? 0,
        earnedBalance: (m['earnedBalance'] as num?)?.toDouble() ?? 0.0,
        lastLat: (m['lastLat'] as num?)?.toDouble(),
        lastLng: (m['lastLng'] as num?)?.toDouble(),
      );
}

class CompanyDispatchAssignment {
  final String dispatchId;
  final String jobId;
  final String companyId;
  final String? linkedSupplierOrderId;
  final String? assignedDriverId;
  final String? vehicleId;
  final CompanyDeliveryDispatchStatus status;
  final String currencyCode;
  final double grossPayoutAmount;
  final double companyNetShare;
  final double driverCompensation;
  final String? proofPhotoDataUri;
  final String? deliveryOtp;
  final double? pickupLat;
  final double? pickupLng;
  final double? dropoffLat;
  final double? dropoffLng;
  final String? settledByActorId;
  final bool isSettled;
  final DateTime createdAt;
  final DateTime? pickedUpAt;
  final DateTime? settledAt;

  const CompanyDispatchAssignment({
    required this.dispatchId,
    required this.jobId,
    required this.companyId,
    this.linkedSupplierOrderId,
    this.assignedDriverId,
    this.vehicleId,
    this.status = CompanyDeliveryDispatchStatus.acceptedByCompany,
    this.currencyCode = 'UGX',
    required this.grossPayoutAmount,
    this.companyNetShare = 0.0,
    this.driverCompensation = 0.0,
    this.proofPhotoDataUri,
    this.deliveryOtp,
    this.pickupLat,
    this.pickupLng,
    this.dropoffLat,
    this.dropoffLng,
    this.settledByActorId,
    this.isSettled = false,
    required this.createdAt,
    this.pickedUpAt,
    this.settledAt,
  });

  CompanyDispatchAssignment copyWith({
    String? assignedDriverId,
    String? vehicleId,
    CompanyDeliveryDispatchStatus? status,
    double? companyNetShare,
    double? driverCompensation,
    String? proofPhotoDataUri,
    String? deliveryOtp,
    double? pickupLat,
    double? pickupLng,
    double? dropoffLat,
    double? dropoffLng,
    String? settledByActorId,
    bool? isSettled,
    DateTime? pickedUpAt,
    DateTime? settledAt,
  }) => CompanyDispatchAssignment(
    dispatchId: dispatchId,
    jobId: jobId,
    companyId: companyId,
    linkedSupplierOrderId: linkedSupplierOrderId,
    assignedDriverId: assignedDriverId ?? this.assignedDriverId,
    vehicleId: vehicleId ?? this.vehicleId,
    status: status ?? this.status,
    currencyCode: currencyCode,
    grossPayoutAmount: grossPayoutAmount,
    companyNetShare: companyNetShare ?? this.companyNetShare,
    driverCompensation: driverCompensation ?? this.driverCompensation,
    proofPhotoDataUri: proofPhotoDataUri ?? this.proofPhotoDataUri,
    deliveryOtp: deliveryOtp ?? this.deliveryOtp,
    pickupLat: pickupLat ?? this.pickupLat,
    pickupLng: pickupLng ?? this.pickupLng,
    dropoffLat: dropoffLat ?? this.dropoffLat,
    dropoffLng: dropoffLng ?? this.dropoffLng,
    settledByActorId: settledByActorId ?? this.settledByActorId,
    isSettled: isSettled ?? this.isSettled,
    createdAt: createdAt,
    pickedUpAt: pickedUpAt ?? this.pickedUpAt,
    settledAt: settledAt ?? this.settledAt,
  );

  Map<String, dynamic> toJson() => {
    'dispatchId': dispatchId,
    'jobId': jobId,
    'companyId': companyId,
    'linkedSupplierOrderId': ?linkedSupplierOrderId,
    'assignedDriverId': ?assignedDriverId,
    'vehicleId': ?vehicleId,
    'status': status.name,
    'currencyCode': currencyCode,
    'grossPayoutAmount': grossPayoutAmount,
    'companyNetShare': companyNetShare,
    'driverCompensation': driverCompensation,
    'proofPhotoDataUri': ?proofPhotoDataUri,
    'deliveryOtp': ?deliveryOtp,
    'pickupLat': ?pickupLat,
    'pickupLng': ?pickupLng,
    'dropoffLat': ?dropoffLat,
    'dropoffLng': ?dropoffLng,
    'settledByActorId': ?settledByActorId,
    'isSettled': isSettled,
    'createdAt': createdAt.toIso8601String(),
    'pickedUpAt': ?pickedUpAt?.toIso8601String(),
    'settledAt': ?settledAt?.toIso8601String(),
  };

  factory CompanyDispatchAssignment.fromJson(Map<String, dynamic> m) {
    final statusRaw = (m['status'] ?? '').toString();
    final status = CompanyDeliveryDispatchStatus.values.firstWhere(
      (e) => e.name == statusRaw,
      orElse: () => CompanyDeliveryDispatchStatus.acceptedByCompany,
    );
    return CompanyDispatchAssignment(
      dispatchId: (m['dispatchId'] ?? '').toString(),
      jobId: (m['jobId'] ?? '').toString(),
      companyId: (m['companyId'] ?? '').toString(),
      linkedSupplierOrderId: m['linkedSupplierOrderId']?.toString(),
      assignedDriverId: m['assignedDriverId']?.toString(),
      vehicleId: m['vehicleId']?.toString(),
      status: status,
      currencyCode: (m['currencyCode'] ?? 'UGX').toString(),
      grossPayoutAmount: (m['grossPayoutAmount'] as num?)?.toDouble() ?? 0.0,
      companyNetShare: (m['companyNetShare'] as num?)?.toDouble() ?? 0.0,
      driverCompensation: (m['driverCompensation'] as num?)?.toDouble() ?? 0.0,
      proofPhotoDataUri: m['proofPhotoDataUri']?.toString(),
      deliveryOtp: m['deliveryOtp']?.toString(),
      pickupLat: (m['pickupLat'] as num?)?.toDouble(),
      pickupLng: (m['pickupLng'] as num?)?.toDouble(),
      dropoffLat: (m['dropoffLat'] as num?)?.toDouble(),
      dropoffLng: (m['dropoffLng'] as num?)?.toDouble(),
      settledByActorId: m['settledByActorId']?.toString(),
      isSettled: (m['isSettled'] as bool?) ?? false,
      createdAt:
          DateTime.tryParse((m['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      pickedUpAt: m['pickedUpAt'] != null
          ? DateTime.tryParse(m['pickedUpAt'].toString())
          : null,
      settledAt: m['settledAt'] != null
          ? DateTime.tryParse(m['settledAt'].toString())
          : null,
    );
  }
}
