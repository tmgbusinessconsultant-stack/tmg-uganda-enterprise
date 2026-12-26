import '../../models/delivery_company_models.dart';
import '../../models/partners/partner_job.dart';
import '../auth/supplier_auth_service.dart';

class DeliveryCompanyFleetService {
  final Map<String, DeliveryCompanyProfile> _companies = {};
  final Map<String, FleetVehicleRecord> _vehicles = {};
  final Map<String, CompanyDriverAccount> _drivers = {};
  final Map<String, CompanyDispatchAssignment> _dispatchesByJobId = {};

  List<DeliveryCompanyProfile> get companies =>
      List.unmodifiable(_companies.values);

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
    bool autoVerify = false,
  }) {
    if (companyName.trim().length < 2) {
      return (error: 'Delivery company name is required.', company: null);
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
      currencyCode: currencyCode,
      isVerified: autoVerify,
      driverCommissionPercent: driverCommissionPercent.clamp(10.0, 95.0),
      createdAt: DateTime.now(),
    );
    _companies[id] = profile;
    return (error: null, company: profile);
  }

  ({String? error, FleetVehicleRecord? vehicle}) registerVehicle({
    required String companyId,
    required String plateNumber,
    required String vehicleType,
  }) {
    if (!_companies.containsKey(companyId)) {
      return (error: 'Delivery company not found.', vehicle: null);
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
    String? vehicleId,
  }) {
    if (!_companies.containsKey(companyId)) {
      return (error: 'Delivery company not found.', driver: null);
    }
    if (fullName.trim().length < 2) {
      return (error: 'Driver full name is required.', driver: null);
    }
    if (licenseNumber.trim().length < 3) {
      return (error: 'Driver license number is required.', driver: null);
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
    final id =
        'drv_${DateTime.now().microsecondsSinceEpoch}_${_drivers.length}';
    final driver = CompanyDriverAccount(
      driverId: id,
      companyId: companyId,
      fullName: fullName.trim(),
      phone: phone.trim(),
      licenseNumber: licenseNumber.trim(),
      assignedVehicleId: vehicleId,
    );
    _drivers[id] = driver;
    return (error: null, driver: driver);
  }

  ({String? error, CompanyDispatchAssignment? dispatch}) acceptJobForCompany({
    required String companyId,
    required PartnerJob job,
  }) {
    final company = _companies[companyId];
    if (company == null || !company.isVerified) {
      return (
        error: 'Only verified delivery companies can claim jobs.',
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
      grossPayoutAmount: job.partnerPayoutAmount,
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
    final dispatch = _dispatchesByJobId[jobId];
    if (dispatch == null || dispatch.companyId != companyId) {
      return 'Unauthorized: dispatch does not belong to this delivery company.';
    }
    if (dispatch.isSettled ||
        dispatch.status == CompanyDeliveryDispatchStatus.delivered) {
      return 'Completed delivery cannot be reassigned.';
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

    // Decrement previous driver's active dispatch count if reassigning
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

  String? completeDeliveryAndSettle({
    required String companyId,
    required String jobId,
    required String proofPhotoUrl,
  }) {
    final company = _companies[companyId];
    final dispatch = _dispatchesByJobId[jobId];
    if (company == null ||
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
    if (proofPhotoUrl.trim().isEmpty) {
      return 'Proof of delivery photo is required before settlement.';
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
      proofPhotoUrl: proofPhotoUrl.trim(),
      companyNetShare: companyNet,
      driverCompensation: driverShare,
      isSettled: true,
      settledAt: DateTime.now(),
    );
    return null;
  }
}
