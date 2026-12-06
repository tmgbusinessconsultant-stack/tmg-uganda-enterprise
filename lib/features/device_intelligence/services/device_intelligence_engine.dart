import '../../../models/catalog_item_model.dart';
import '../../../services/offline/tmg_store.dart';
import '../domain/device_registry_models.dart';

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
  final Map<String, DeviceRegistryEntry> deviceRegistry = {};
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
    _appendRegistryTimeline(
      imeiOrSerial: scan.imeiOrSerial,
      companyId: scan.companyId,
      model: scan.model,
      osLabel: scan.os.label,
      healthScore: scan.overallHealthScore,
      category: 'DIAGNOSTIC',
      title: 'Hardware Diagnostic (${scan.overallHealthScore}/100)',
      details:
          'Tested ${scan.os.label} at station ${scan.stationId}. Failures: ${failures.isEmpty ? "None" : failures.join(", ")}.',
      actorName: actorName,
    );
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
    _appendRegistryTimeline(
      imeiOrSerial: cert.imeiOrSerial,
      companyId: cert.companyId,
      model: cert.deviceModel,
      osLabel: scan.os.label,
      healthScore: cert.healthScore,
      category: 'CERTIFICATE',
      title: '${cert.docType.label} Issued (${cert.certificateId})',
      details: 'QR Verification: ${cert.qrVerificationUrl}',
      actorName: actorName,
      certificateId: cert.certificateId,
    );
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
    _appendRegistryTimeline(
      imeiOrSerial: asset.imeiOrSerial,
      companyId: asset.companyId,
      model: asset.deviceModel,
      osLabel: asset.os.label,
      healthScore: asset.healthScore,
      category: 'OWNERSHIP',
      title: 'Registered Enterprise Asset (${asset.assetId})',
      details:
          'Assigned to ${asset.ownerName} (${asset.department}, ${asset.locationBranch}).',
      actorName: actorName,
      assetId: asset.assetId,
    );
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
    final cohort = scans.where((s) => s.os == scan.os).toList();
    final cohortAvgScore = cohort.isEmpty
        ? scan.overallHealthScore.toDouble()
        : cohort.fold<int>(0, (sum, s) => sum + s.overallHealthScore) /
              cohort.length;
    final cohortAvgBattery = cohort.isEmpty
        ? scan.batteryHealthPercent.toDouble()
        : cohort.fold<int>(0, (sum, s) => sum + s.batteryHealthPercent) /
              cohort.length;

    final baseVal =
        scan.os == TargetDeviceOs.ios || scan.os == TargetDeviceOs.macos
        ? 680.0
        : 480.0;
    final cohortAdjustment = (scan.overallHealthScore >= cohortAvgScore)
        ? 1.04
        : 0.94;
    final multiplier = ((scan.overallHealthScore / 100.0) * cohortAdjustment)
        .clamp(0.35, 1.05);
    final tradeIn = double.parse(
      (baseVal * multiplier * 0.72).toStringAsFixed(2),
    );
    final resale = double.parse((baseVal * multiplier).toStringAsFixed(2));

    final batteryRisk = (100 - scan.batteryHealthPercent) * 1.15;
    final hwRisk = scan.failuresFound.length * 22.0;
    final failureProbPct = (batteryRisk + hwRisk).clamp(4.0, 96.0).round();
    final needsBattery =
        scan.batteryHealthPercent < 82 ||
        scan.batteryHealthPercent < (cohortAvgBattery - 10);

    return AiDeviceValuationInsight(
      deviceModel: scan.model,
      currentHealthScore: scan.overallHealthScore,
      failurePrediction:
          '90-Day Failure Probability: $failureProbPct% (Cohort Avg Health: ${cohortAvgScore.toStringAsFixed(1)}/100). '
          '${needsBattery ? "Battery replacement advised soon (${scan.batteryHealthPercent}% vs cohort ${cohortAvgBattery.toStringAsFixed(0)}%)." : (scan.failuresFound.isNotEmpty ? "Faults: ${scan.failuresFound.join(", ")}." : "Optimal hardware stability.")}',
      recommendedRepair: needsBattery
          ? 'OEM Battery Pack Replacement + Thermal Calibration'
          : scan.failuresFound.isNotEmpty
          ? 'OEM Component Replacement: ${scan.failuresFound.first}'
          : 'Certified Grade-A Ready (No Repair Needed)',
      suggestedParts: [
        if (needsBattery) 'OEM Battery Assembly (${scan.model})',
        ...scan.failuresFound.map((f) => 'OEM $f Replacement Kit'),
        if (!needsBattery && scan.failuresFound.isEmpty)
          'OEM Certified Packaging & Seal',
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
    unawaited(DeviceIntelligencePersistence.syncAllToCloud());
  }

  void _appendRegistryTimeline({
    required String imeiOrSerial,
    required String companyId,
    required String model,
    required String osLabel,
    required int healthScore,
    required String category,
    required String title,
    required String details,
    required String actorName,
    String? assetId,
    String? certificateId,
    String? inventoryItemId,
    bool? publishedToMarketplace,
    String? conditionGrade,
    double? askingPriceUsd,
  }) {
    final key = imeiOrSerial.trim();
    final now = DateTime.now().toUtc();
    final ev = DeviceTimelineEvent(
      eventId: 'EVT-${now.microsecondsSinceEpoch}',
      category: category,
      title: title,
      details: details,
      actorName: actorName,
      timestampUtc: now,
    );
    final existing = deviceRegistry[key];
    if (existing == null) {
      deviceRegistry[key] = DeviceRegistryEntry(
        imeiOrSerial: key,
        companyId: companyId,
        model: model,
        osLabel: osLabel,
        latestHealthScore: healthScore,
        assetId: assetId,
        latestCertificateId: certificateId,
        inventoryItemId: inventoryItemId,
        publishedToMarketplace: publishedToMarketplace ?? false,
        conditionGrade: conditionGrade,
        askingPriceUsd: askingPriceUsd,
        timeline: [ev],
      );
    } else {
      deviceRegistry[key] = existing.copyWith(
        latestHealthScore: healthScore,
        assetId: assetId ?? existing.assetId,
        latestCertificateId: certificateId ?? existing.latestCertificateId,
        inventoryItemId: inventoryItemId ?? existing.inventoryItemId,
        publishedToMarketplace:
            publishedToMarketplace ?? existing.publishedToMarketplace,
        conditionGrade: conditionGrade ?? existing.conditionGrade,
        askingPriceUsd: askingPriceUsd ?? existing.askingPriceUsd,
        timeline: [ev, ...existing.timeline],
      );
    }
  }

  /// Phase 8: Convert certified device scan into a live TMG POS Inventory item
  CatalogItemModel syncCertifiedDeviceToInventory({
    required TmgStore store,
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String scanId,
    required double costPrice,
    required double sellingPrice,
  }) {
    final scan = scans.firstWhere((s) => s.scanId == scanId);
    final cert = certificates.where((c) => c.scanId == scanId).isNotEmpty
        ? certificates.firstWhere((c) => c.scanId == scanId)
        : null;
    final itemId = 'di_inv_${DateTime.now().millisecondsSinceEpoch}';
    final label = cert != null
        ? '${scan.model} [TMG Certified ${scan.overallHealthScore}/100 - ${cert.certificateId}]'
        : '${scan.model} [Health ${scan.overallHealthScore}/100]';
    final item = CatalogItemModel(
      id: itemId,
      businessId: store.activeBusiness.id,
      branchId: store.activeBusiness.branches.first.id,
      name: label,
      category: 'Certified Refurbished Devices',
      barcode: scan.imeiOrSerial,
      costPriceUGX: costPrice,
      sellingPriceUGX: sellingPrice,
      stockQty: 1,
      reorderLevel: 1,
    );
    store.allCatalogItems.insert(0, item);
    _appendRegistryTimeline(
      imeiOrSerial: scan.imeiOrSerial,
      companyId: scan.companyId,
      model: scan.model,
      osLabel: scan.os.label,
      healthScore: scan.overallHealthScore,
      category: 'INVENTORY',
      title: 'Synced to TMG POS Inventory',
      details:
          'Created Inventory SKU $itemId (Barcode/IMEI: ${scan.imeiOrSerial}) at selling price $sellingPrice.',
      actorName: actorName,
      certificateId: cert?.certificateId,
      inventoryItemId: itemId,
    );
    _log(
      companyId: scan.companyId,
      branchId: scan.branchId,
      stationId: scan.stationId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'INVENTORY_ITEM_SYNCED',
      details:
          'Synced certified device ${scan.model} (${scan.imeiOrSerial}) to POS Inventory ($itemId).',
    );
    return item;
  }

  /// Phase 9: Publish certified device directly to TMG Public Marketplace with QR certificate & condition grade
  Future<CatalogItemModel> publishCertifiedDeviceToMarketplace({
    required TmgStore store,
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String scanId,
    required double askingPrice,
    String conditionGrade = 'Grade A+ Certified',
  }) async {
    final scan = scans.firstWhere((s) => s.scanId == scanId);
    final cert = certificates.where((c) => c.scanId == scanId).isNotEmpty
        ? certificates.firstWhere((c) => c.scanId == scanId)
        : generateCertificate(
            actorRole: actorRole,
            actorName: actorName,
            scanId: scanId,
            companyName: store.activeBusiness.businessName,
            docType: CertificateDocType.refurbishmentCertificate,
          );
    final existingIdx = store.allCatalogItems.indexWhere(
      (i) =>
          i.businessId == store.activeBusiness.id &&
          i.barcode == scan.imeiOrSerial,
    );
    final CatalogItemModel publishedItem;
    if (existingIdx != -1) {
      final old = store.allCatalogItems[existingIdx];
      publishedItem = CatalogItemModel(
        id: old.id,
        businessId: old.businessId,
        branchId: old.branchId,
        name: '${scan.model} ($conditionGrade - QR ${cert.certificateId})',
        category: 'Certified Refurbished Devices',
        barcode: scan.imeiOrSerial,
        costPriceUGX: old.costPriceUGX,
        sellingPriceUGX: askingPrice,
        stockQty: old.stockQty,
        reorderLevel: old.reorderLevel,
        isPublishedToMarketplace: true,
      );
      store.allCatalogItems[existingIdx] = publishedItem;
    } else {
      publishedItem = CatalogItemModel(
        id: 'di_mkt_${DateTime.now().millisecondsSinceEpoch}',
        businessId: store.activeBusiness.id,
        branchId: store.activeBusiness.branches.first.id,
        name: '${scan.model} ($conditionGrade - QR ${cert.certificateId})',
        category: 'Certified Refurbished Devices',
        barcode: scan.imeiOrSerial,
        costPriceUGX: askingPrice * 0.72,
        sellingPriceUGX: askingPrice,
        stockQty: 1,
        reorderLevel: 1,
        isPublishedToMarketplace: true,
      );
      store.allCatalogItems.insert(0, publishedItem);
    }
    await store.syncMarketplaceItemToCloud(publishedItem);
    _appendRegistryTimeline(
      imeiOrSerial: scan.imeiOrSerial,
      companyId: scan.companyId,
      model: scan.model,
      osLabel: scan.os.label,
      healthScore: scan.overallHealthScore,
      category: 'MARKETPLACE',
      title: 'Published to TMG Marketplace',
      details:
          'Published $conditionGrade listing (${publishedItem.id}) with QR Cert ${cert.certificateId} at $askingPrice.',
      actorName: actorName,
      certificateId: cert.certificateId,
      inventoryItemId: publishedItem.id,
      publishedToMarketplace: true,
      conditionGrade: conditionGrade,
      askingPriceUsd: askingPrice,
    );
    _log(
      companyId: scan.companyId,
      branchId: scan.branchId,
      stationId: scan.stationId,
      actorName: actorName,
      actorRole: actorRole,
      action: 'MARKETPLACE_CERTIFIED_LISTING_PUBLISHED',
      details:
          'Published ${scan.model} (${scan.imeiOrSerial}) to Marketplace with QR Cert ${cert.certificateId}.',
    );
    return publishedItem;
  }

  /// Phase 13: Global Unified Search across IMEI, Serial, Asset ID, Certificate ID, Customer, Station, License & Technician
  List<Map<String, String>> globalSearch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final hits = <Map<String, String>>[];
    for (final l in licenses) {
      if (l.licenseId.toLowerCase().contains(q) ||
          l.companyName.toLowerCase().contains(q)) {
        hits.add({
          'type': 'LICENSE',
          'id': l.licenseId,
          'title': '${l.companyName} (${l.tier.label})',
          'subtitle': 'Limit: ${l.deviceLimit} devices',
        });
      }
    }
    for (final s in stations) {
      if (s.stationId.toLowerCase().contains(q) ||
          s.stationName.toLowerCase().contains(q) ||
          s.assignedTechnician.toLowerCase().contains(q)) {
        hits.add({
          'type': 'STATION',
          'id': s.stationId,
          'title': s.stationName,
          'subtitle': 'Tech: ${s.assignedTechnician} ? ${s.status.label}',
        });
      }
    }
    for (final sc in scans) {
      if (sc.imeiOrSerial.toLowerCase().contains(q) ||
          sc.model.toLowerCase().contains(q) ||
          sc.technicianName.toLowerCase().contains(q)) {
        hits.add({
          'type': 'DIAGNOSTIC',
          'id': sc.scanId,
          'title': '${sc.model} (${sc.imeiOrSerial})',
          'subtitle':
              'Score: ${sc.overallHealthScore}/100 ? Tech: ${sc.technicianName}',
        });
      }
    }
    for (final c in certificates) {
      if (c.certificateId.toLowerCase().contains(q) ||
          c.imeiOrSerial.toLowerCase().contains(q)) {
        hits.add({
          'type': 'CERTIFICATE',
          'id': c.certificateId,
          'title': '${c.docType.label} (${c.certificateId})',
          'subtitle': '${c.deviceModel} ? Score ${c.healthScore}/100',
        });
      }
    }
    for (final a in assets) {
      if (a.assetId.toLowerCase().contains(q) ||
          a.imeiOrSerial.toLowerCase().contains(q) ||
          a.ownerName.toLowerCase().contains(q)) {
        hits.add({
          'type': 'ASSET',
          'id': a.assetId,
          'title': '${a.deviceModel} (${a.assetId})',
          'subtitle': 'Owner: ${a.ownerName} ? ${a.locationBranch}',
        });
      }
    }
    return hits;
  }

  /// Phase 14: Advanced Branch, Technician & Failure Trend Analytics
  Map<String, dynamic> computeAdvancedAnalytics() {
    final byBranch = <String, int>{};
    final byTechnician = <String, int>{};
    final failureFreq = <String, int>{};
    double totalBattery = 0;
    for (final s in scans) {
      byBranch[s.branchId] = (byBranch[s.branchId] ?? 0) + 1;
      byTechnician[s.technicianName] =
          (byTechnician[s.technicianName] ?? 0) + 1;
      totalBattery += s.batteryHealthPercent;
      for (final f in s.failuresFound) {
        failureFreq[f] = (failureFreq[f] ?? 0) + 1;
      }
    }
    final avgBattery = scans.isEmpty ? 0.0 : (totalBattery / scans.length);
    return {
      'totalTested': scans.length,
      'byBranch': byBranch,
      'byTechnician': byTechnician,
      'failureFrequency': failureFreq,
      'averageBatteryHealth': double.parse(avgBattery.toStringAsFixed(1)),
      'totalRevenueUsd': scans.fold<double>(
        0.0,
        (sum, s) => sum + s.serviceFeeUsd,
      ),
    };
  }

  /// Phase 16: Enterprise Asset Lifecycle (Transfer Ownership, Depreciation & Maintenance)
  EnterpriseDeviceAsset transferAssetOwnership({
    required DeviceIntelligenceRole actorRole,
    required String actorName,
    required String assetId,
    required String newOwnerName,
    required String newDepartment,
    required String newBranchLocation,
  }) {
    _assertRole(actorRole, const {
      DeviceIntelligenceRole.platformOwner,
      DeviceIntelligenceRole.branchAdmin,
    }, 'transfer enterprise asset ownership');
    final idx = assets.indexWhere((a) => a.assetId == assetId);
    if (idx == -1) throw StateError('Asset $assetId not found.');
    final cur = assets[idx];
    final updated = EnterpriseDeviceAsset(
      assetId: cur.assetId,
      companyId: cur.companyId,
      ownerName: newOwnerName.trim(),
      department: newDepartment.trim(),
      locationBranch: newBranchLocation.trim(),
      deviceModel: cur.deviceModel,
      imeiOrSerial: cur.imeiOrSerial,
      os: cur.os,
      warrantyStatus: cur.warrantyStatus,
      purchaseDateUtc: cur.purchaseDateUtc,
      healthScore: cur.healthScore,
      serviceHistory: [
        'Transferred to ${newOwnerName.trim()} (${newDepartment.trim()}, ${newBranchLocation.trim()})',
        ...cur.serviceHistory,
      ],
    );
    assets[idx] = updated;
    _log(
      companyId: cur.companyId,
      branchId: newBranchLocation,
      stationId: 'ASSET_LIFECYCLE',
      actorName: actorName,
      actorRole: actorRole,
      action: 'ASSET_OWNERSHIP_TRANSFERRED',
      details:
          'Transferred Asset $assetId (${cur.deviceModel}) to ${newOwnerName.trim()}.',
    );
    return updated;
  }

  /// Phase 17: Stripe & Tap Station Billing Usage Metering & Quota Check
  Map<String, dynamic> getStationBillingSummary(String companyId) {
    final activeLics = licenses
        .where((l) => l.companyId == companyId && l.isEnabled)
        .toList();
    final totalAllowedDevices = activeLics.fold<int>(
      0,
      (sum, l) => sum + l.deviceLimit,
    );
    final monthlySubscriptionUsd = activeLics.fold<double>(
      0.0,
      (sum, l) => sum + l.tier.monthlyUsd,
    );
    final companyScans = scans.where((s) => s.companyId == companyId).length;
    final companyCerts = certificates
        .where((c) => c.companyId == companyId)
        .length;
    return {
      'companyId': companyId,
      'activeLicenses': activeLics.length,
      'licensedStations': stations
          .where((s) => s.companyId == companyId)
          .length,
      'totalDeviceQuota': totalAllowedDevices,
      'diagnosticsUsed': companyScans,
      'certificatesIssued': companyCerts,
      'monthlyRecurringUsd': monthlySubscriptionUsd,
      'monthlyRecurringQar': double.parse(
        (monthlySubscriptionUsd * 3.64).toStringAsFixed(2),
      ),
      'gatewaysSupported': const [
        'Stripe Global (USD)',
        'Tap GCC / NAPS (QAR)',
      ],
    };
  }
}
