import 'dart:convert';

import 'package:crypto/crypto.dart';

enum DeviceIntelligenceRole {
  platformOwner('Platform Owner'),
  branchAdmin('Branch Admin'),
  technician('Technician');

  final String label;
  const DeviceIntelligenceRole(this.label);
}

enum DeviceLicenseTier {
  standard('Standard', 10, 49.0),
  pro('Pro', 25, 99.0),
  enterprise('Enterprise', 100, 249.0);

  final String label;
  final int defaultDeviceLimit;
  final double monthlyUsd;
  const DeviceLicenseTier(this.label, this.defaultDeviceLimit, this.monthlyUsd);
}

enum StationLifecycleStatus {
  active('Active'),
  online('Online'),
  offline('Offline'),
  locked('Locked'),
  suspended('Suspended'),
  revoked('Revoked');

  final String label;
  const StationLifecycleStatus(this.label);
}

enum TargetDeviceOs {
  android('Android'),
  ios('iOS / iPadOS'),
  windows('Windows'),
  macos('macOS'),
  linux('Linux');

  final String label;
  const TargetDeviceOs(this.label);
}

enum CertificateDocType {
  diagnosticCertificate('Diagnostic Certificate'),
  refurbishmentCertificate('Refurbishment Certificate'),
  assetVerification('Asset Verification'),
  warrantyReport('Warranty Report'),
  repairReport('Repair Report'),
  deviceHealthScore('Device Health Score');

  final String label;
  const CertificateDocType(this.label);
}

class DeviceLicenseRecord {
  final String licenseId;
  final String companyId;
  final String companyName;
  final DeviceLicenseTier tier;
  final int deviceLimit;
  final bool isEnabled;
  final bool recoveryEnabled;
  final bool aiIntelligenceEnabled;
  final DateTime issuedAtUtc;
  final DateTime expiresAtUtc;
  final String provisionedBy;

  const DeviceLicenseRecord({
    required this.licenseId,
    required this.companyId,
    required this.companyName,
    required this.tier,
    required this.deviceLimit,
    this.isEnabled = true,
    this.recoveryEnabled = true,
    this.aiIntelligenceEnabled = true,
    required this.issuedAtUtc,
    required this.expiresAtUtc,
    required this.provisionedBy,
  });

  DeviceLicenseRecord copyWith({
    bool? isEnabled,
    bool? recoveryEnabled,
    bool? aiIntelligenceEnabled,
    int? deviceLimit,
  }) {
    return DeviceLicenseRecord(
      licenseId: licenseId,
      companyId: companyId,
      companyName: companyName,
      tier: tier,
      deviceLimit: deviceLimit ?? this.deviceLimit,
      isEnabled: isEnabled ?? this.isEnabled,
      recoveryEnabled: recoveryEnabled ?? this.recoveryEnabled,
      aiIntelligenceEnabled:
          aiIntelligenceEnabled ?? this.aiIntelligenceEnabled,
      issuedAtUtc: issuedAtUtc,
      expiresAtUtc: expiresAtUtc,
      provisionedBy: provisionedBy,
    );
  }
}

class RepairStationRecord {
  final String stationId;
  final String companyId;
  final String branchId;
  final String stationName;
  final String licenseId;
  final DeviceLicenseTier licenseTier;
  final int deviceLimit;
  final StationLifecycleStatus status;
  final String assignedTechnician;
  final String installerFileName;
  final String installerBindingSignature;
  final String? registeredDeviceUuid;
  final String? registeredComputerName;
  final String? registeredWindowsId;
  final DateTime createdAtUtc;
  final DateTime? lastHeartbeatUtc;

  const RepairStationRecord({
    required this.stationId,
    required this.companyId,
    required this.branchId,
    required this.stationName,
    required this.licenseId,
    required this.licenseTier,
    required this.deviceLimit,
    required this.status,
    required this.assignedTechnician,
    required this.installerFileName,
    required this.installerBindingSignature,
    this.registeredDeviceUuid,
    this.registeredComputerName,
    this.registeredWindowsId,
    required this.createdAtUtc,
    this.lastHeartbeatUtc,
  });

  bool get isActivated =>
      (registeredDeviceUuid ?? '').isNotEmpty &&
      status != StationLifecycleStatus.revoked &&
      status != StationLifecycleStatus.locked &&
      status != StationLifecycleStatus.suspended;

  RepairStationRecord copyWith({
    String? branchId,
    StationLifecycleStatus? status,
    String? assignedTechnician,
    String? registeredDeviceUuid,
    String? registeredComputerName,
    String? registeredWindowsId,
    DateTime? lastHeartbeatUtc,
  }) {
    return RepairStationRecord(
      stationId: stationId,
      companyId: companyId,
      branchId: branchId ?? this.branchId,
      stationName: stationName,
      licenseId: licenseId,
      licenseTier: licenseTier,
      deviceLimit: deviceLimit,
      status: status ?? this.status,
      assignedTechnician: assignedTechnician ?? this.assignedTechnician,
      installerFileName: installerFileName,
      installerBindingSignature: installerBindingSignature,
      registeredDeviceUuid: registeredDeviceUuid ?? this.registeredDeviceUuid,
      registeredComputerName:
          registeredComputerName ?? this.registeredComputerName,
      registeredWindowsId: registeredWindowsId ?? this.registeredWindowsId,
      createdAtUtc: createdAtUtc,
      lastHeartbeatUtc: lastHeartbeatUtc ?? this.lastHeartbeatUtc,
    );
  }

  Map<String, dynamic> buildBoundInstallerManifest() {
    final payload = {
      'product': 'TMG_DEVICE_STUDIO_ENTERPRISE',
      'distribution': 'ADMIN_PORTAL_PRIVATE_ONLY',
      'companyId': companyId,
      'branchId': branchId,
      'stationId': stationId,
      'stationName': stationName,
      'licenseId': licenseId,
      'licenseTier': licenseTier.name,
      'deviceLimit': deviceLimit,
      'installerFileName': installerFileName,
      'bindingSignature': installerBindingSignature,
      'issuedAtUtc': createdAtUtc.toIso8601String(),
    };
    return payload;
  }

  static String computeBindingHash({
    required String companyId,
    required String stationId,
    required String licenseId,
  }) {
    final raw = 'TMG_DI_BIND|$companyId|$stationId|$licenseId';
    return sha256
        .convert(utf8.encode(raw))
        .toString()
        .substring(0, 24)
        .toUpperCase();
  }
}

class DiagnosticScanResult {
  final String scanId;
  final String companyId;
  final String branchId;
  final String stationId;
  final String technicianName;
  final TargetDeviceOs os;
  final String model;
  final String imeiOrSerial;
  final String cpuSpec;
  final String ramSpec;
  final String storageSpec;
  final String gpuSpec;
  final String osVersion;
  final int batteryHealthPercent;
  final int overallHealthScore;
  final Map<String, bool> hardwareChecks;
  final List<String> failuresFound;
  final double serviceFeeUsd;
  final DateTime scannedAtUtc;

  const DiagnosticScanResult({
    required this.scanId,
    required this.companyId,
    required this.branchId,
    required this.stationId,
    required this.technicianName,
    required this.os,
    required this.model,
    required this.imeiOrSerial,
    required this.cpuSpec,
    required this.ramSpec,
    required this.storageSpec,
    required this.gpuSpec,
    required this.osVersion,
    required this.batteryHealthPercent,
    required this.overallHealthScore,
    required this.hardwareChecks,
    required this.failuresFound,
    required this.serviceFeeUsd,
    required this.scannedAtUtc,
  });
}

class DeviceCertificateRecord {
  final String certificateId;
  final String scanId;
  final String companyId;
  final String companyName;
  final String stationId;
  final CertificateDocType docType;
  final String deviceModel;
  final String imeiOrSerial;
  final int healthScore;
  final String technicianSignature;
  final String digitalSignatureHash;
  final String qrVerificationUrl;
  final DateTime issuedAtUtc;

  const DeviceCertificateRecord({
    required this.certificateId,
    required this.scanId,
    required this.companyId,
    required this.companyName,
    required this.stationId,
    required this.docType,
    required this.deviceModel,
    required this.imeiOrSerial,
    required this.healthScore,
    required this.technicianSignature,
    required this.digitalSignatureHash,
    required this.qrVerificationUrl,
    required this.issuedAtUtc,
  });
}

class EnterpriseDeviceAsset {
  final String assetId;
  final String companyId;
  final String ownerName;
  final String department;
  final String locationBranch;
  final String deviceModel;
  final String imeiOrSerial;
  final TargetDeviceOs os;
  final String warrantyStatus;
  final DateTime purchaseDateUtc;
  final int healthScore;
  final List<String> serviceHistory;

  const EnterpriseDeviceAsset({
    required this.assetId,
    required this.companyId,
    required this.ownerName,
    required this.department,
    required this.locationBranch,
    required this.deviceModel,
    required this.imeiOrSerial,
    required this.os,
    required this.warrantyStatus,
    required this.purchaseDateUtc,
    required this.healthScore,
    required this.serviceHistory,
  });
}

class DeviceAuditEntry {
  final String auditId;
  final String companyId;
  final String branchId;
  final String stationId;
  final String actorName;
  final DeviceIntelligenceRole actorRole;
  final String action;
  final String details;
  final DateTime timestampUtc;

  const DeviceAuditEntry({
    required this.auditId,
    required this.companyId,
    required this.branchId,
    required this.stationId,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.details,
    required this.timestampUtc,
  });
}

class AiDeviceValuationInsight {
  final String deviceModel;
  final int currentHealthScore;
  final String failurePrediction;
  final String recommendedRepair;
  final List<String> suggestedParts;
  final double estimatedTradeInUsd;
  final double estimatedResaleUsd;
  const AiDeviceValuationInsight({
    required this.deviceModel,
    required this.currentHealthScore,
    required this.failurePrediction,
    required this.recommendedRepair,
    required this.suggestedParts,
    required this.estimatedTradeInUsd,
    required this.estimatedResaleUsd,
  });
}
