import '../../models/delivery_company_models.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_profile.dart';
import '../auth/supplier_auth_service.dart';
import '../security/audit_log_service.dart';

class DeliveryCompanyFleetService {
  final Map<String, DeliveryCompanyProfile> _companies = {};
  final Map<String, FleetVehicleRecord> _vehicles = {};
  final Map<String, CompanyDriverAccount> _drivers = {};
  final Map<String, CompanyDispatchAssignment> _dispatchesByJobId = {};

  List<DeliveryCompanyProfile> get companies =>
      List.unmodifiable(_companies.values);

  DeliveryCompanyProfile? companyById(String companyId) =>
      _companies[companyId];

  List<FleetVehicleRecord> vehiclesForCompany(String companyId) => _vehicles
      .values
      .where((v) => v.companyId == companyId)
      .toList(growable: false);

  List<CompanyDriverAccount> driversForCompany(String companyId) => _drivers
      .values
      .where((d) => d.companyId == companyId)
      .toList(growable: false);

  CompanyDispatchAssignment? dispatchForJob(String jobId) =>
      _dispatchesByJobId[jobId];

  List<CompanyDispatchAssignment> dispatchesForCompany(String companyId) =>
      _dispatchesByJobId.values
          .where((d) => d.companyId == companyId)
          .toList(growable: false);

  List<CompanyDispatchAssignment> dispatchesForDriver(String driverId) =>
      _dispatchesByJobId.values
          .where((d) => d.assignedDriverId == driverId)
          .toList(growable: false);

  static bool isValidDeliveryProofEvidence(String proofUri) {
    final clean = proofUri.trim();
    if (clean.isEmpty) return false;
    final lower = clean.toLowerCase();
    if (lower.startsWith('data:image/') && lower.contains(';base64,')) {
      final commaIdx = clean.indexOf(',');
      return commaIdx != -1 &&
          clean.substring(commaIdx + 1).trim().length >= 16;
    }
    if (lower.startsWith('https://')) {
      return clean.length >= 16;
    }
    return false;
  }

  ({String? error, DeliveryCompanyProfile? company}) registerCompany({
    required String companyName,
    String registrationNumber = '',
    required String adminName,
    required String adminPhone,
    required String adminPlainPin,
    String countryCode = 'UG',
    String city = 'Kampala',
    String currencyCode = 'UGX',
    double driverCommissionPercent = 70.0,
  }) {
    if (companyName.trim().length < 2) {
      return (error: 'Delivery company name is required.', company: null);
    }
    if (registrationNumber.trim().length < 3) {
      return (
        error: 'Commercial registration number is required for KYC review.',
        company: null,
      );
    }
    if (adminName.trim().length < 2) {
      return (error: 'Administrator name is required.', company: null);
    }
    final pinErr = SupplierAuthService.validateNewPin(
      adminPlainPin,
      supplierPhone: adminPhone,
    );
    if (pinErr != null) {
      return (error: pinErr, company: null);
    }
    final salt = SupplierAuthService.generateSalt();
    final hash = SupplierAuthService.hashPin(adminPlainPin, salt);
    final id =
        'dlv_${DateTime.now().microsecondsSinceEpoch}_${_companies.length}';
    final profile = DeliveryCompanyProfile(
      companyId: id,
      companyName: companyName.trim(),
      registrationNumber: registrationNumber.trim(),
      adminName: adminName.trim(),
      adminPhone: adminPhone.trim(),
      adminPinHash: hash,
      adminPinSalt: salt,
      countryCode: countryCode,
      city: city,
      currencyCode: currencyCode.trim().toUpperCase(),
      verificationStatus: CompanyVerificationStatus.pendingReview,
      driverCommissionPercent: driverCommissionPercent.clamp(10.0, 95.0),
      createdAt: DateTime.now(),
    );
    _companies[id] = profile;
    AuditLogService.record(
      actorRole: '3PL_APPLICANT',
      actorName: profile.adminName,
      businessId: id,
      action: 'DELIVERY_COMPANY_REGISTERED',
      details:
          'Registered ${profile.companyName} (CR: ${profile.registrationNumber}) for KYC review.',
    );
    return (error: null, company: profile);
  }

  String? approveCompany({
    required String companyId,
    required String reviewedByAdmin,
    required String verifierRole,
  }) {
    final role = verifierRole.trim().toUpperCase();
    if (role != 'TMG_ADMIN' && role != 'PLATFORM_ADMIN' && role != 'BOSS') {
      return 'Unauthorized: only authorized platform administrators can verify delivery companies.';
    }
    if (reviewedByAdmin.trim().isEmpty) {
      return 'Reviewer name is required.';
    }
    final company = _companies[companyId];
    if (company == null) return 'Delivery company not found.';
    final now = DateTime.now();
    _companies[companyId] = company.copyWith(
      verificationStatus: CompanyVerificationStatus.verified,
      verifiedBy: reviewedByAdmin.trim(),
      verifiedAt: now,
    );
    AuditLogService.record(
      actorRole: role,
      actorName: reviewedByAdmin.trim(),
      businessId: companyId,
      action: 'DELIVERY_COMPANY_VERIFIED',
      details: 'Approved 3PL KYC for ${company.companyName}.',
    );
    return null;
  }

  String? suspendCompany({
    required String companyId,
    required String reviewedByAdmin,
    required String verifierRole,
    required String reason,
  }) {
    final role = verifierRole.trim().toUpperCase();
    if (role != 'TMG_ADMIN' && role != 'PLATFORM_ADMIN' && role != 'BOSS') {
      return 'Unauthorized: only authorized platform administrators can suspend delivery companies.';
    }
    final company = _companies[companyId];
    if (company == null) return 'Delivery company not found.';
    _companies[companyId] = company.copyWith(
      verificationStatus: CompanyVerificationStatus.suspended,
      suspensionReason: reason.trim().isEmpty
          ? 'Compliance review hold'
          : reason.trim(),
    );
    AuditLogService.record(
      actorRole: role,
      actorName: reviewedByAdmin.trim(),
      businessId: companyId,
      action: 'DELIVERY_COMPANY_SUSPENDED',
      details: 'Suspended ${company.companyName}: ${reason.trim()}',
    );
    return null;
  }

  DeliveryCompanyProfile? authenticateCompanyAdmin({
    required String companyId,
    required String plainPin,
  }) {
    final company = _companies[companyId];
    if (company == null || company.isSuspended) return null;
    final ok = SupplierAuthService.verifyPin(
      plainPin: plainPin,
      storedHash: company.adminPinHash,
      storedSalt: company.adminPinSalt,
    );
    return ok ? company : null;
  }

  ({String? error, FleetVehicleRecord? vehicle}) registerVehicle({
    required String companyId,
    required String plateNumber,
    required String vehicleType,
  }) {
    final company = _companies[companyId];
    if (company == null || company.isSuspended) {
      return (error: 'Delivery company not found or suspended.', vehicle: null);
    }
    final cleanPlate = plateNumber.trim().toUpperCase();
    if (cleanPlate.length < 4) {
      return (error: 'Valid vehicle plate number is required.', vehicle: null);
    }
    final id =
        'veh_${DateTime.now().microsecondsSinceEpoch}_${_vehicles.length}';
    final vehicle = FleetVehicleRecord(
      vehicleId: id,
      companyId: companyId,
      plateNumber: cleanPlate,
      vehicleType: vehicleType.trim().isEmpty
          ? 'Motorbike'
          : vehicleType.trim(),
    );
    _vehicles[id] = vehicle;
    return (error: null, vehicle: vehicle);
  }

  ({String? error, CompanyDriverAccount? driver}) registerDriver({
    required String companyId,
    required String fullName,
    required String phone,
    required String licenseNumber,
    required String driverPlainPin,
    String? vehicleId,
  }) {
    final company = _companies[companyId];
    if (company == null || company.isSuspended) {
      return (error: 'Delivery company not found or suspended.', driver: null);
    }
    if (fullName.trim().length < 2) {
      return (error: 'Driver full name is required.', driver: null);
    }
    if (licenseNumber.trim().length < 3) {
      return (error: 'Driver license number is required.', driver: null);
    }
    final pinErr = SupplierAuthService.validateNewPin(
      driverPlainPin,
      supplierPhone: phone,
    );
    if (pinErr != null) {
      return (error: pinErr, driver: null);
    }
    if (vehicleId != null && vehicleId.isNotEmpty) {
      final veh = _vehicles[vehicleId];
      if (veh == null || veh.companyId != companyId) {
        return (
          error: 'Vehicle does not belong to this delivery company.',
          driver: null,
        );
      }
    }
    final salt = SupplierAuthService.generateSalt();
    final hash = SupplierAuthService.hashPin(driverPlainPin, salt);
    final id =
        'drv_${DateTime.now().microsecondsSinceEpoch}_${_drivers.length}';
    final driver = CompanyDriverAccount(
      driverId: id,
      companyId: companyId,
      fullName: fullName.trim(),
      phone: phone.trim(),
      licenseNumber: licenseNumber.trim(),
      driverPinHash: hash,
      driverPinSalt: salt,
      assignedVehicleId: vehicleId,
    );
    _drivers[id] = driver;
    return (error: null, driver: driver);
  }

  CompanyDriverAccount? authenticateCompanyDriver({
    required String companyId,
    required String driverId,
    required String plainPin,
  }) {
    final company = _companies[companyId];
    if (company == null || !company.isVerified || company.isSuspended) {
      return null;
    }
    final driver = _drivers[driverId];
    if (driver == null || driver.companyId != companyId || !driver.isActive) {
      return null;
    }
    final ok = SupplierAuthService.verifyPin(
      plainPin: plainPin,
      storedHash: driver.driverPinHash,
      storedSalt: driver.driverPinSalt,
    );
    return ok ? driver : null;
  }

  ({String? error, CompanyDispatchAssignment? dispatch}) acceptJobForCompany({
    required String companyId,
    required PartnerJob job,
    String? linkedSupplierOrderId,
  }) {
    final company = _companies[companyId];
    if (company == null || !company.isVerified || company.isSuspended) {
      return (
        error: 'Only KYC-verified, active delivery companies can claim jobs.',
        dispatch: null,
      );
    }
    if (job.requiredPartnerType != PartnerType.deliveryRider) {
      return (error: 'This job is not a delivery job.', dispatch: null);
    }
    if (company.currencyCode.trim().toUpperCase() !=
        job.currencyCode.trim().toUpperCase()) {
      return (
        error:
            'Currency mismatch: company operates in ${company.currencyCode}, job is in ${job.currencyCode}.',
        dispatch: null,
      );
    }
    if (_dispatchesByJobId.containsKey(job.jobId) ||
        job.status != PartnerJobStatus.open ||
        (job.assignedPartnerId ?? '').isNotEmpty) {
      return (
        error: 'Job ${job.jobId} is already claimed or unavailable.',
        dispatch: null,
      );
    }
    final dispatch = CompanyDispatchAssignment(
      dispatchId:
          'dsp_${DateTime.now().microsecondsSinceEpoch}_${_dispatchesByJobId.length}',
      jobId: job.jobId,
      companyId: companyId,
      linkedSupplierOrderId: linkedSupplierOrderId,
      currencyCode: job.currencyCode,
      grossPayoutAmount: job.partnerPayoutAmount,
      deliveryOtp: job.deliveryOtp,
      createdAt: DateTime.now(),
    );
    _dispatchesByJobId[job.jobId] = dispatch;
    return (error: null, dispatch: dispatch);
  }

  String? assignOrReassignDriver({
    required String companyId,
    required String jobId,
    required String driverId,
    String? vehicleId,
  }) {
    final company = _companies[companyId];
    if (company == null || !company.isVerified || company.isSuspended) {
      return 'Delivery company is not verified or is suspended.';
    }
    final dispatch = _dispatchesByJobId[jobId];
    if (dispatch == null || dispatch.companyId != companyId) {
      return 'Unauthorized: dispatch does not belong to this delivery company.';
    }
    if (dispatch.isSettled ||
        dispatch.status == CompanyDeliveryDispatchStatus.delivered ||
        dispatch.status == CompanyDeliveryDispatchStatus.pickedUp) {
      return 'Picked-up or completed delivery cannot be reassigned.';
    }
    final driver = _drivers[driverId];
    if (driver == null || driver.companyId != companyId || !driver.isActive) {
      return 'Driver is inactive or does not belong to this delivery company.';
    }
    final resolvedVehicleId = vehicleId ?? driver.assignedVehicleId;
    if (resolvedVehicleId != null && resolvedVehicleId.isNotEmpty) {
      final veh = _vehicles[resolvedVehicleId];
      if (veh == null || veh.companyId != companyId || !veh.isActive) {
        return 'Selected vehicle is inactive or owned by another company.';
      }
    }

    if (dispatch.assignedDriverId != null &&
        dispatch.assignedDriverId != driverId) {
      final prevDriver = _drivers[dispatch.assignedDriverId!];
      if (prevDriver != null) {
        _drivers[prevDriver.driverId] = prevDriver.copyWith(
          activeDispatches: (prevDriver.activeDispatches - 1).clamp(0, 999),
        );
      }
    }
    if (dispatch.assignedDriverId != driverId) {
      _drivers[driverId] = driver.copyWith(
        activeDispatches: driver.activeDispatches + 1,
      );
    }

    _dispatchesByJobId[jobId] = dispatch.copyWith(
      assignedDriverId: driverId,
      vehicleId: resolvedVehicleId,
      status: CompanyDeliveryDispatchStatus.driverAssigned,
    );
    return null;
  }

  String? confirmDriverPickup({
    required String companyId,
    required String jobId,
    required String driverId,
    double? pickupLat,
    double? pickupLng,
  }) {
    final dispatch = _dispatchesByJobId[jobId];
    if (dispatch == null || dispatch.companyId != companyId) {
      return 'Unauthorized or unknown dispatch.';
    }
    if (dispatch.assignedDriverId != driverId) {
      return 'Unauthorized: job is not assigned to this driver.';
    }
    if (dispatch.status != CompanyDeliveryDispatchStatus.driverAssigned) {
      return 'Cannot confirm pickup from status ${dispatch.status.name}.';
    }
    if (pickupLat != null && pickupLng != null) {
      final drv = _drivers[driverId];
      if (drv != null) {
        _drivers[driverId] = drv.copyWith(
          lastLat: pickupLat,
          lastLng: pickupLng,
        );
      }
    }
    _dispatchesByJobId[jobId] = dispatch.copyWith(
      status: CompanyDeliveryDispatchStatus.pickedUp,
      pickupLat: pickupLat,
      pickupLng: pickupLng,
      pickedUpAt: DateTime.now(),
    );
    return null;
  }

  String? completeDeliveryAndSettle({
    required String companyId,
    required String jobId,
    required String proofPhotoDataUri,
    String? driverId,
    String? providedOtp,
    double? dropoffLat,
    double? dropoffLng,
  }) {
    final company = _companies[companyId];
    final dispatch = _dispatchesByJobId[jobId];
    if (company == null ||
        company.isSuspended ||
        dispatch == null ||
        dispatch.companyId != companyId) {
      return 'Unauthorized or unknown company dispatch.';
    }
    if (dispatch.isSettled) {
      return 'Delivery $jobId has already been settled.';
    }
    if (dispatch.assignedDriverId == null ||
        dispatch.assignedDriverId!.isEmpty) {
      return 'Assign an authorized company driver before completing delivery.';
    }
    if (driverId != null &&
        driverId.isNotEmpty &&
        dispatch.assignedDriverId != driverId) {
      return 'Unauthorized: only the assigned driver can submit delivery proof.';
    }
    if (dispatch.status != CompanyDeliveryDispatchStatus.pickedUp &&
        dispatch.status != CompanyDeliveryDispatchStatus.driverAssigned) {
      return 'Invalid dispatch state for settlement: ${dispatch.status.name}.';
    }
    if (!isValidDeliveryProofEvidence(proofPhotoDataUri)) {
      return 'Genuine photographic proof (data:image/...;base64,... or HTTPS storage URL) is required.';
    }
    final expectedOtp = (dispatch.deliveryOtp ?? '').trim();
    if (expectedOtp.isNotEmpty && (providedOtp ?? '').trim() != expectedOtp) {
      return 'Invalid recipient delivery OTP.';
    }

    final driver = _drivers[dispatch.assignedDriverId!];
    if (driver == null) {
      return 'Assigned driver record missing.';
    }

    final driverShare = double.parse(
      (dispatch.grossPayoutAmount * (company.driverCommissionPercent / 100.0))
          .toStringAsFixed(2),
    );
    final companyNet = double.parse(
      (dispatch.grossPayoutAmount - driverShare).toStringAsFixed(2),
    );

    _drivers[driver.driverId] = driver.copyWith(
      activeDispatches: (driver.activeDispatches - 1).clamp(0, 999),
      earnedBalance: double.parse(
        (driver.earnedBalance + driverShare).toStringAsFixed(2),
      ),
      lastLat: dropoffLat ?? driver.lastLat,
      lastLng: dropoffLng ?? driver.lastLng,
    );
    _companies[companyId] = company.copyWith(
      totalCompanyRevenue: double.parse(
        (company.totalCompanyRevenue + companyNet).toStringAsFixed(2),
      ),
      totalDriverPayouts: double.parse(
        (company.totalDriverPayouts + driverShare).toStringAsFixed(2),
      ),
      completedDeliveries: company.completedDeliveries + 1,
    );
    _dispatchesByJobId[jobId] = dispatch.copyWith(
      status: CompanyDeliveryDispatchStatus.delivered,
      proofPhotoDataUri: proofPhotoDataUri.trim(),
      dropoffLat: dropoffLat,
      dropoffLng: dropoffLng,
      settledByActorId: driver.driverId,
      companyNetShare: companyNet,
      driverCompensation: driverShare,
      isSettled: true,
      settledAt: DateTime.now(),
    );

    AuditLogService.record(
      actorRole: '3PL_DELIVERY',
      actorName: '${company.companyName} / ${driver.fullName}',
      businessId: companyId,
      action: 'DELIVERY_COMPANY_SETTLEMENT',
      details:
          'Job $jobId settled (${dispatch.currencyCode} ${dispatch.grossPayoutAmount.toStringAsFixed(2)}): driver=${driverShare.toStringAsFixed(2)}, company=${companyNet.toStringAsFixed(2)}.',
    );
    return null;
  }

  Map<String, dynamic> toJson() => {
    'companies': _companies.values.map((c) => c.toJson()).toList(),
    'vehicles': _vehicles.values.map((v) => v.toJson()).toList(),
    'drivers': _drivers.values.map((d) => d.toJson()).toList(),
    'dispatches': _dispatchesByJobId.values.map((d) => d.toJson()).toList(),
  };

  void hydrateFromJson(Map<String, dynamic> json) {
    _companies.clear();
    _vehicles.clear();
    _drivers.clear();
    _dispatchesByJobId.clear();

    for (final raw in (json['companies'] as List? ?? const [])) {
      if (raw is Map) {
        final c = DeliveryCompanyProfile.fromJson(
          Map<String, dynamic>.from(raw),
        );
        if (c.companyId.isNotEmpty) _companies[c.companyId] = c;
      }
    }
    for (final raw in (json['vehicles'] as List? ?? const [])) {
      if (raw is Map) {
        final v = FleetVehicleRecord.fromJson(Map<String, dynamic>.from(raw));
        if (v.vehicleId.isNotEmpty) _vehicles[v.vehicleId] = v;
      }
    }
    for (final raw in (json['drivers'] as List? ?? const [])) {
      if (raw is Map) {
        final d = CompanyDriverAccount.fromJson(Map<String, dynamic>.from(raw));
        if (d.driverId.isNotEmpty) _drivers[d.driverId] = d;
      }
    }
    for (final raw in (json['dispatches'] as List? ?? const [])) {
      if (raw is Map) {
        final dsp = CompanyDispatchAssignment.fromJson(
          Map<String, dynamic>.from(raw),
        );
        if (dsp.jobId.isNotEmpty) _dispatchesByJobId[dsp.jobId] = dsp;
      }
    }
  }
}
