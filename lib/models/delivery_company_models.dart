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
  final bool isVerified;
  final double driverCommissionPercent; // e.g. 70% to driver, 30% to company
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
    this.isVerified = false,
    this.driverCommissionPercent = 70.0,
    this.totalCompanyRevenue = 0.0,
    this.totalDriverPayouts = 0.0,
    this.completedDeliveries = 0,
    required this.createdAt,
  });

  DeliveryCompanyProfile copyWith({
    bool? isVerified,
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
    isVerified: isVerified ?? this.isVerified,
    driverCommissionPercent:
        driverCommissionPercent ?? this.driverCommissionPercent,
    totalCompanyRevenue: totalCompanyRevenue ?? this.totalCompanyRevenue,
    totalDriverPayouts: totalDriverPayouts ?? this.totalDriverPayouts,
    completedDeliveries: completedDeliveries ?? this.completedDeliveries,
    createdAt: createdAt,
  );
}

class FleetVehicleRecord {
  final String vehicleId;
  final String companyId;
  final String plateNumber;
  final String vehicleType; // Motorbike, Van, Box Truck
  final bool isActive;

  const FleetVehicleRecord({
    required this.vehicleId,
    required this.companyId,
    required this.plateNumber,
    required this.vehicleType,
    this.isActive = true,
  });
}

class CompanyDriverAccount {
  final String driverId;
  final String companyId;
  final String fullName;
  final String phone;
  final String licenseNumber;
  final String? assignedVehicleId;
  final bool isActive;
  final int activeDispatches;
  final double earnedBalance;

  const CompanyDriverAccount({
    required this.driverId,
    required this.companyId,
    required this.fullName,
    required this.phone,
    required this.licenseNumber,
    this.assignedVehicleId,
    this.isActive = true,
    this.activeDispatches = 0,
    this.earnedBalance = 0.0,
  });

  CompanyDriverAccount copyWith({
    String? assignedVehicleId,
    bool? isActive,
    int? activeDispatches,
    double? earnedBalance,
  }) => CompanyDriverAccount(
    driverId: driverId,
    companyId: companyId,
    fullName: fullName,
    phone: phone,
    licenseNumber: licenseNumber,
    assignedVehicleId: assignedVehicleId ?? this.assignedVehicleId,
    isActive: isActive ?? this.isActive,
    activeDispatches: activeDispatches ?? this.activeDispatches,
    earnedBalance: earnedBalance ?? this.earnedBalance,
  );
}

class CompanyDispatchAssignment {
  final String dispatchId;
  final String jobId;
  final String companyId;
  final String? assignedDriverId;
  final String? vehicleId;
  final CompanyDeliveryDispatchStatus status;
  final double grossPayoutAmount;
  final double companyNetShare;
  final double driverCompensation;
  final String? proofPhotoUrl;
  final bool isSettled;
  final DateTime createdAt;
  final DateTime? settledAt;

  const CompanyDispatchAssignment({
    required this.dispatchId,
    required this.jobId,
    required this.companyId,
    this.assignedDriverId,
    this.vehicleId,
    this.status = CompanyDeliveryDispatchStatus.acceptedByCompany,
    required this.grossPayoutAmount,
    this.companyNetShare = 0.0,
    this.driverCompensation = 0.0,
    this.proofPhotoUrl,
    this.isSettled = false,
    required this.createdAt,
    this.settledAt,
  });

  CompanyDispatchAssignment copyWith({
    String? assignedDriverId,
    String? vehicleId,
    CompanyDeliveryDispatchStatus? status,
    double? companyNetShare,
    double? driverCompensation,
    String? proofPhotoUrl,
    bool? isSettled,
    DateTime? settledAt,
  }) => CompanyDispatchAssignment(
    dispatchId: dispatchId,
    jobId: jobId,
    companyId: companyId,
    assignedDriverId: assignedDriverId ?? this.assignedDriverId,
    vehicleId: vehicleId ?? this.vehicleId,
    status: status ?? this.status,
    grossPayoutAmount: grossPayoutAmount,
    companyNetShare: companyNetShare ?? this.companyNetShare,
    driverCompensation: driverCompensation ?? this.driverCompensation,
    proofPhotoUrl: proofPhotoUrl ?? this.proofPhotoUrl,
    isSettled: isSettled ?? this.isSettled,
    createdAt: createdAt,
    settledAt: settledAt ?? this.settledAt,
  );
}
