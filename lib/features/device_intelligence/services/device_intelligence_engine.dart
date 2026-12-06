import 'dart:async';

import 'device_intelligence_persistence.dart';

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../domain/device_intelligence_models.dart';

class DeviceIntelligenceEngine {
  static final DeviceIntelligenceEngine instance = DeviceIntelligenceEngine._();
  DeviceIntelligenceEngine._();
  bool _moduleEnabledGlobally = false;
  bool get isModuleEnabledGlobally => _moduleEnabledGlobally;
  void restoreGlobalFlag(bool v) => _moduleEnabledGlobally = v;
  final List<DeviceLicenseRecord> licenses = [];
  final List<RepairStationRecord> stations = [];
  final List<DiagnosticScanResult> scans = [];
  final List<DeviceCertificateRecord> certificates = [];
  final List<EnterpriseDeviceAsset> assets = [];
  final List<DeviceAuditEntry> auditLogs = [];
  void setGlobalModuleEnabled({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required bool enabled,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
    }, 'toggle Device Intelligence module');
    _moduleEnabledGlobally = enabled;
    _log(
      companyId: 'PLATFORM_HQ',
      branchId: 'ALL',
      stationId: 'HQ',
      actorName: actorName,
      actorRole: actorRole,
      action: enabled ? 'MODULE_ENABLED' : 'MODULE_DISABLED',
      details:
          'Platform Owner set TMG Device Intelligence active state to $enabled.',
    );
  }

  void _assertRole(
    DeviceIntelligenceRole actual,
    Set<DeviceIntelligenceRole> allowed,
    String operation,
  ) {
    if (!allowed.contains(actual)) {
      throw StateError(
        'RBAC_DENIED: Role ${actual.label} is not authorized to $operation.',
      );
    }
  }

  DeviceLicenseRecord provisionLicense({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String companyId,
    required String companyName,
    required DeviceLicenseTier tier,
    int? customDeviceLimit,
    int validDays = 365,
    bool recoveryEnabled = true,
    bool aiIntelligenceEnabled = true,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
    }, 'provision licenses');
    final now = DateTime.now().toUtc();
    final licId =
        'LIC-DI-${now.millisecondsSinceEpoch.toString().substring(6)}';
    final rec = DeviceLicenseRecord(
      licenseId: licId,
      companyId: companyId.trim(),
      companyName: companyName.trim(),
      tier: tier,
      deviceLimit: customDeviceLimit ?? tier.defaultDeviceLimit,
      isEnabled: true,
      recoveryEnabled: recoveryEnabled,
      aiIntelligenceEnabled: aiIntelligenceEnabled,
      issuedAtUtc: now,
      expiresAtUtc: now.add(Duration(days: validDays)),
      provisionedBy: actorName.trim(),
    );
    licenses.insert(0, rec);
    _log(
      companyId: rec.companyId,
      branchId: 'ALL',
      stationId: 'LICENSING',
      actorName: actorName,
      actorRole: actorRole,
      action: 'LICENSE_PROVISIONED',
      details:
          'Provisioned ${tier.label} license ${rec.licenseId} (Limit: ${rec.deviceLimit} devices) for ${rec.companyName}.',
    );
    return rec;
  }

  RepairStationRecord createStationAndGenerateInstaller({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String companyId,
    required String branchId,
    required String stationName,
    required String licenseId,
    required String assignedTechnician,
    int? overrideDeviceLimit,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
    }, 'create stations & generate bound installers');
    final lic = licenses.firstWhere(
      (l) =>
          l.licenseId == licenseId && l.companyId == companyId && l.isEnabled,
      orElse: () => throw StateError(
        'Active license $licenseId not found for company $companyId.',
      ),
    );
    final now = DateTime.now().toUtc();
    final stId = 'STN-${now.millisecondsSinceEpoch.toString().substring(7)}';
    final safeSlug = stationName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final exeName =
        'TMG_Device_Studio_${safeSlug.isEmpty ? stId : safeSlug}.exe';
    final sig = RepairStationRecord.computeBindingHash(
      companyId: companyId,
      stationId: stId,
      licenseId: lic.licenseId,
    );
    final station = RepairStationRecord(
      stationId: stId,
      companyId: companyId,
      branchId: branchId,
      stationName: stationName.trim(),
      licenseId: lic.licenseId,
      licenseTier: lic.tier,
      deviceLimit: overrideDeviceLimit ?? lic.deviceLimit,
      status: StationLifecycleStatus.active,
      assignedTechnician: assignedTechnician.trim(),
      installerFileName: exeName,
      installerBindingSignature: sig,
      createdAtUtc: now,
    );
    stations.insert(0, station);
    _log(
      companyId: companyId,
      branchId: branchId,
      stationId: stId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'STATION_CREATED_INSTALLER_GENERATED',
      details:
          'Created station "${station.stationName}" ($stId) and generated bound installer $exeName [Sig: $sig].',
    );
    return station;
  }

  RepairStationRecord activateStationInstallation({
    required String companyId,
    required String stationId,
    required String licenseId,
    required String bindingSignature,
    required String deviceUuid,
    required String computerName,
    required String windowsId,
  }) {
    final idx = stations.indexWhere(
      (s) =>
          s.stationId == stationId &&
          s.companyId == companyId &&
          s.licenseId == licenseId,
    );
    if (idx == -1) {
      throw StateError(
        'ACTIVATION_REJECTED: Unknown Station ID, Company ID, or License ID.',
      );
    }
    final current = stations[idx];
    if (current.installerBindingSignature != bindingSignature) {
      throw StateError(
        'ACTIVATION_REJECTED: Installer binding signature mismatch.',
      );
    }
    if (current.status == StationLifecycleStatus.revoked ||
        current.status == StationLifecycleStatus.locked ||
        current.status == StationLifecycleStatus.suspended) {
      throw StateError(
        'ACTIVATION_REJECTED: Station is ${current.status.label}.',
      );
    }
    if ((current.registeredDeviceUuid ?? '').isNotEmpty &&
        current.registeredDeviceUuid != deviceUuid) {
      throw StateError(
        'ACTIVATION_REJECTED: Station already bound to hardware UUID ${current.registeredDeviceUuid}.',
      );
    }
    final updated = current.copyWith(
      status: StationLifecycleStatus.online,
      registeredDeviceUuid: deviceUuid.trim(),
      registeredComputerName: computerName.trim(),
      registeredWindowsId: windowsId.trim(),
      lastHeartbeatUtc: DateTime.now().toUtc(),
    );
    stations[idx] = updated;
    _log(
      companyId: companyId,
      branchId: updated.branchId,
      stationId: stationId,
      actorName: computerName,
      actorRole: DeviceIntelligenceRole.technician,
      action: 'STATION_CLOUD_ACTIVATED',
      details:
          'Bound station $stationId to PC "$computerName" (UUID: $deviceUuid, WinID: $windowsId).',
    );
    return updated;
  }

  RepairStationRecord controlStation({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String stationId,
    required String command,
    String? newTechnician,
    String? newBranchId,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
      DeviceIntelligenceRole.branchAdmin,
    }, 'control repair station');
    final idx = stations.indexWhere((s) => s.stationId == stationId);
    if (idx == -1) throw StateError('Station $stationId not found.');
    final cur = stations[idx];
    final cmd = command.trim().toUpperCase();
    if ((cmd == 'REVOKE' || cmd == 'TRANSFER') &&
        actorRole != DeviceIntelligenceRole.platformOwner) {
      throw StateError('RBAC_DENIED: Only Platform Owner can $cmd a station.');
    }
    RepairStationRecord next = cur;
    if (cmd == 'DISABLE') {
      next = cur.copyWith(status: StationLifecycleStatus.suspended);
    } else if (cmd == 'LOCK') {
      next = cur.copyWith(status: StationLifecycleStatus.locked);
    } else if (cmd == 'REVOKE') {
      next = cur.copyWith(status: StationLifecycleStatus.revoked);
    } else if (cmd == 'ACTIVATE') {
      next = cur.copyWith(status: StationLifecycleStatus.active);
    } else if (cmd == 'REASSIGN' && (newTechnician ?? '').trim().isNotEmpty) {
      next = cur.copyWith(assignedTechnician: newTechnician!.trim());
    } else if (cmd == 'TRANSFER' && (newBranchId ?? '').trim().isNotEmpty) {
      next = cur.copyWith(branchId: newBranchId!.trim());
    }
    stations[idx] = next;
    _log(
      companyId: next.companyId,
      branchId: next.branchId,
      stationId: next.stationId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'STATION_$cmd',
      details:
          'Executed $cmd on station ${next.stationName} (${next.stationId}) -> Status: ${next.status.label}.',
    );
    return next;
  }

  DiagnosticScanResult recordDiagnosticScan({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String stationId,
    required TargetDeviceOs os,
    required String model,
    required String imeiOrSerial,
    required String cpuSpec,
    required String ramSpec,
    required String storageSpec,
    required String gpuSpec,
    required String osVersion,
    required int batteryHealthPercent,
    required Map<String, bool> hardwareChecks,
    double serviceFeeUsd = 15.0,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
      DeviceIntelligenceRole.branchAdmin,
      DeviceIntelligenceRole.technician,
    }, 'run device diagnostics');
    final st = stations.firstWhere(
      (s) => s.stationId == stationId,
      orElse: () => throw StateError('Station $stationId not found.'),
    );
    if (st.status == StationLifecycleStatus.locked ||
        st.status == StationLifecycleStatus.revoked ||
        st.status == StationLifecycleStatus.suspended) {
      throw StateError(
        'STATION_BLOCKED: Station ${st.stationId} is ${st.status.label}.',
      );
    }
    final failures = hardwareChecks.entries
        .where((e) => !e.value)
        .map((e) => e.key)
        .toList();
    final passedCount = hardwareChecks.values.where((v) => v).length;
    final hwScore = hardwareChecks.isEmpty
        ? 100
        : ((passedCount / hardwareChecks.length) * 100).round();
    final overall =
        ((hwScore * 0.65) + (batteryHealthPercent.clamp(0, 100) * 0.35))
            .round();
    final now = DateTime.now().toUtc();
    final scan = DiagnosticScanResult(
      scanId: 'SCN-${now.millisecondsSinceEpoch.toString().substring(6)}',
      companyId: st.companyId,
      branchId: st.branchId,
      stationId: st.stationId,
      technicianName: actorName,
      os: os,
      model: model.trim(),
      imeiOrSerial: imeiOrSerial.trim(),
      cpuSpec: cpuSpec.trim(),
      ramSpec: ramSpec.trim(),
      storageSpec: storageSpec.trim(),
      gpuSpec: gpuSpec.trim(),
      osVersion: osVersion.trim(),
      batteryHealthPercent: batteryHealthPercent.clamp(0, 100),
      overallHealthScore: overall.clamp(0, 100),
      hardwareChecks: Map<String, bool>.unmodifiable(hardwareChecks),
      failuresFound: List.unmodifiable(failures),
      serviceFeeUsd: serviceFeeUsd,
      scannedAtUtc: now,
    );
    scans.insert(0, scan);
    _log(
      companyId: st.companyId,
      branchId: st.branchId,
      stationId: st.stationId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'DEVICE_DIAGNOSTIC_COMPLETED',
      details:
          'Tested ${os.label} ${scan.model} (${scan.imeiOrSerial}) -> Health ${scan.overallHealthScore}/100, Failures: ${failures.length}.',
    );
    return scan;
  }

  void executeAuthorizedRecoveryWorkflow({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String stationId,
    required String deviceSerial,
    required String workflowType,
    required bool ownerConsentVerified,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
      DeviceIntelligenceRole.branchAdmin,
      DeviceIntelligenceRole.technician,
    }, 'run authorized recovery workflow');
    final st = stations.firstWhere(
      (s) => s.stationId == stationId,
      orElse: () => throw StateError('Station $stationId not found.'),
    );
    final lic = licenses.firstWhere(
      (l) => l.licenseId == st.licenseId,
      orElse: () => throw StateError('License ${st.licenseId} not found.'),
    );
    if (!lic.recoveryEnabled) {
      throw StateError(
        'PERMISSION_DENIED: Recovery Center is disabled by Platform Owner on license ${lic.licenseId}.',
      );
    }
    if (!ownerConsentVerified) {
      throw StateError(
        'COMPLIANCE_BLOCK: Verified device owner authorization is mandatory before recovery/wipe.',
      );
    }
    _log(
      companyId: st.companyId,
      branchId: st.branchId,
      stationId: st.stationId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'RECOVERY_$workflowType',
      details:
          'Executed $workflowType on authorized device $deviceSerial at station ${st.stationId}.',
    );
  }

  DeviceCertificateRecord generateCertificate({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String scanId,
    required String companyName,
    required CertificateDocType docType,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
      DeviceIntelligenceRole.branchAdmin,
      DeviceIntelligenceRole.technician,
    }, 'generate diagnostic certificate');
    final scan = scans.firstWhere(
      (s) => s.scanId == scanId,
      orElse: () => throw StateError('Scan $scanId not found.'),
    );
    final now = DateTime.now().toUtc();
    final certId = 'CERT-${now.millisecondsSinceEpoch.toString().substring(6)}';
    final sig = sha256
        .convert(
          utf8.encode(
            '$certId|${scan.imeiOrSerial}|${scan.overallHealthScore}|$actorName',
          ),
        )
        .toString()
        .substring(0, 20)
        .toUpperCase();
    final cert = DeviceCertificateRecord(
      certificateId: certId,
      scanId: scan.scanId,
      companyId: scan.companyId,
      companyName: companyName,
      stationId: scan.stationId,
      docType: docType,
      deviceModel: scan.model,
      imeiOrSerial: scan.imeiOrSerial,
      healthScore: scan.overallHealthScore,
      technicianSignature: '$actorName (${actorRole.label})',
      digitalSignatureHash: sig,
      qrVerificationUrl: 'https://tmgbusinessconsulting.com/verify/$certId',
      issuedAtUtc: now,
    );
    certificates.insert(0, cert);
    _log(
      companyId: scan.companyId,
      branchId: scan.branchId,
      stationId: scan.stationId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'CERTIFICATE_ISSUED',
      details:
          'Issued ${docType.label} ($certId) for ${scan.model} [QR Sig: $sig].',
    );
    return cert;
  }

  EnterpriseDeviceAsset registerDeviceAsAsset({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String scanId,
    required String ownerName,
    required String department,
    required String locationBranch,
    String warrantyStatus = '12 Months Active',
  }) {
    final scan = scans.firstWhere((s) => s.scanId == scanId);
    final now = DateTime.now().toUtc();
    final asset = EnterpriseDeviceAsset(
      assetId: 'AST-${now.millisecondsSinceEpoch.toString().substring(6)}',
      companyId: scan.companyId,
      ownerName: ownerName.trim(),
      department: department.trim(),
      locationBranch: locationBranch.trim(),
      deviceModel: scan.model,
      imeiOrSerial: scan.imeiOrSerial,
      os: scan.os,
      warrantyStatus: warrantyStatus,
      purchaseDateUtc: now,
      healthScore: scan.overallHealthScore,
      serviceHistory: [
        'Initial Certified Scan ${scan.scanId} (Score: ${scan.overallHealthScore}/100)',
      ],
    );
    assets.insert(0, asset);
    _log(
      companyId: scan.companyId,
      branchId: scan.branchId,
      stationId: scan.stationId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'ASSET_REGISTERED',
      details:
          'Registered ${scan.model} (${scan.imeiOrSerial}) as Asset ${asset.assetId} assigned to ${asset.ownerName}.',
    );
    return asset;
  }

  AiDeviceValuationInsight analyzeDeviceWithAi(DiagnosticScanResult scan) {
    final baseVal =
        scan.os == TargetDeviceOs.ios || scan.os == TargetDeviceOs.macos
        ? 680.0
        : 480.0;
    final multiplier = (scan.overallHealthScore / 100.0).clamp(0.35, 1.0);
    final tradeIn = double.parse(
      (baseVal * multiplier * 0.72).toStringAsFixed(2),
    );
    final resale = double.parse((baseVal * multiplier).toStringAsFixed(2));
    final needsBattery = scan.batteryHealthPercent < 82;
    return AiDeviceValuationInsight(
      deviceModel: scan.model,
      currentHealthScore: scan.overallHealthScore,
      failurePrediction: needsBattery
          ? 'Battery degradation risk within 60-90 days (${scan.batteryHealthPercent}% capacity).'
          : scan.failuresFound.isNotEmpty
          ? 'Immediate component attention needed: ${scan.failuresFound.join(", ")}.'
          : 'Low failure risk over next 12 months.',
      recommendedRepair: needsBattery
          ? 'OEM Battery Replacement + Thermal Paste Calibration'
          : scan.failuresFound.isNotEmpty
          ? 'Replace/calibrate ${scan.failuresFound.first}'
          : 'No repair required ? Ready for Certified Resale',
      suggestedParts: [
        if (needsBattery) 'OEM Li-Ion Battery Pack (${scan.model})',
        ...scan.failuresFound.map((f) => 'OEM $f Module'),
        if (!needsBattery && scan.failuresFound.isEmpty)
          'Protective Tempered Kit (Optional)',
      ],
      estimatedTradeInUsd: tradeIn,
      estimatedResaleUsd: resale,
    );
  }

  void _log({
    required String companyId,
    required String branchId,
    required String stationId,
    required String actorName,
    required DeviceIntelligenceRole actorRole,
    required String action,
    required String details,
  }) {
    auditLogs.insert(
      0,
      DeviceAuditEntry(
        auditId: 'AUD-${DateTime.now().microsecondsSinceEpoch}',
        companyId: companyId,
        branchId: branchId,
        stationId: stationId,
        actorName: actorName,
        actorRole: actorRole,
        action: action,
        details: details,
        timestampUtc: DateTime.now().toUtc(),
      ),
    );
    unawaited(DeviceIntelligencePersistence.persistSnapshot());
  }
}
