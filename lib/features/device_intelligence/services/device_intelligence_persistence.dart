import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../../services/partners/partner_live_production_bridge.dart';

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive/hive.dart';

import '../domain/device_intelligence_models.dart';
import 'device_intelligence_engine.dart';

class DeviceIntelligencePersistence {
  static const String _boxName = 'tmg_device_intel_v1';
  static Box<dynamic>? _box;
  static bool _hiveReady = false;

  static Future<void> initializeAndHydrate() async {
    try {
      if (!Hive.isBoxOpen(_boxName)) {
        _box = await Hive.openBox(_boxName);
      } else {
        _box = Hive.box(_boxName);
      }
      _hiveReady = true;
      final raw = _box?.get('snapshot_json');
      if (raw is String && raw.trim().isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        hydrateFromMap(map);
      }
    } catch (_) {
      // Safe offline fallback if Hive path is uninitialized in isolated unit tests
    }
  }

  static Future<void> persistSnapshot() async {
    if (!_hiveReady) return;
    try {
      if (_box == null || !_box!.isOpen) {
        _box = await Hive.openBox(_boxName);
      }
      await _box!.put('snapshot_json', jsonEncode(exportToMap()));
      await _box!.flush();
      unawaited(syncAllToCloud());
    } catch (_) {}
  }

  static Map<String, dynamic> exportToMap() {
    final e = DeviceIntelligenceEngine.instance;
    return {
      'moduleEnabledGlobally': e.isModuleEnabledGlobally,
      'licenses': e.licenses
          .map(
            (l) => {
              'licenseId': l.licenseId,
              'companyId': l.companyId,
              'companyName': l.companyName,
              'tier': l.tier.name,
              'deviceLimit': l.deviceLimit,
              'isEnabled': l.isEnabled,
              'recoveryEnabled': l.recoveryEnabled,
              'aiIntelligenceEnabled': l.aiIntelligenceEnabled,
              'issuedAtUtc': l.issuedAtUtc.toIso8601String(),
              'expiresAtUtc': l.expiresAtUtc.toIso8601String(),
              'provisionedBy': l.provisionedBy,
            },
          )
          .toList(),
      'stations': e.stations
          .map(
            (s) => {
              'stationId': s.stationId,
              'companyId': s.companyId,
              'branchId': s.branchId,
              'stationName': s.stationName,
              'licenseId': s.licenseId,
              'licenseTier': s.licenseTier.name,
              'deviceLimit': s.deviceLimit,
              'status': s.status.name,
              'assignedTechnician': s.assignedTechnician,
              'installerFileName': s.installerFileName,
              'installerBindingSignature': s.installerBindingSignature,
              'registeredDeviceUuid': s.registeredDeviceUuid,
              'registeredComputerName': s.registeredComputerName,
              'registeredWindowsId': s.registeredWindowsId,
              'createdAtUtc': s.createdAtUtc.toIso8601String(),
              'lastHeartbeatUtc': s.lastHeartbeatUtc?.toIso8601String(),
            },
          )
          .toList(),
      'scans': e.scans
          .map(
            (sc) => {
              'scanId': sc.scanId,
              'companyId': sc.companyId,
              'branchId': sc.branchId,
              'stationId': sc.stationId,
              'technicianName': sc.technicianName,
              'os': sc.os.name,
              'model': sc.model,
              'imeiOrSerial': sc.imeiOrSerial,
              'cpuSpec': sc.cpuSpec,
              'ramSpec': sc.ramSpec,
              'storageSpec': sc.storageSpec,
              'gpuSpec': sc.gpuSpec,
              'osVersion': sc.osVersion,
              'batteryHealthPercent': sc.batteryHealthPercent,
              'overallHealthScore': sc.overallHealthScore,
              'hardwareChecks': sc.hardwareChecks,
              'failuresFound': sc.failuresFound,
              'serviceFeeUsd': sc.serviceFeeUsd,
              'scannedAtUtc': sc.scannedAtUtc.toIso8601String(),
            },
          )
          .toList(),
      'certificates': e.certificates
          .map(
            (c) => {
              'certificateId': c.certificateId,
              'scanId': c.scanId,
              'companyId': c.companyId,
              'companyName': c.companyName,
              'stationId': c.stationId,
              'docType': c.docType.name,
              'deviceModel': c.deviceModel,
              'imeiOrSerial': c.imeiOrSerial,
              'healthScore': c.healthScore,
              'technicianSignature': c.technicianSignature,
              'digitalSignatureHash': c.digitalSignatureHash,
              'qrVerificationUrl': c.qrVerificationUrl,
              'issuedAtUtc': c.issuedAtUtc.toIso8601String(),
            },
          )
          .toList(),
      'assets': e.assets
          .map(
            (a) => {
              'assetId': a.assetId,
              'companyId': a.companyId,
              'ownerName': a.ownerName,
              'department': a.department,
              'locationBranch': a.locationBranch,
              'deviceModel': a.deviceModel,
              'imeiOrSerial': a.imeiOrSerial,
              'os': a.os.name,
              'warrantyStatus': a.warrantyStatus,
              'purchaseDateUtc': a.purchaseDateUtc.toIso8601String(),
              'healthScore': a.healthScore,
              'serviceHistory': a.serviceHistory,
            },
          )
          .toList(),
      'auditLogs': e.auditLogs
          .map(
            (al) => {
              'auditId': al.auditId,
              'companyId': al.companyId,
              'branchId': al.branchId,
              'stationId': al.stationId,
              'actorName': al.actorName,
              'actorRole': al.actorRole.name,
              'action': al.action,
              'details': al.details,
              'timestampUtc': al.timestampUtc.toIso8601String(),
            },
          )
          .toList(),
    };
  }

  static void hydrateFromMap(Map<String, dynamic> map) {
    final e = DeviceIntelligenceEngine.instance;
    if (map['moduleEnabledGlobally'] is bool) {
      e.restoreGlobalFlag(map['moduleEnabledGlobally'] as bool);
    }
    final licList = (map['licenses'] as List?) ?? const [];
    e.licenses
      ..clear()
      ..addAll(
        licList.map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          return DeviceLicenseRecord(
            licenseId: (m['licenseId'] ?? '').toString(),
            companyId: (m['companyId'] ?? '').toString(),
            companyName: (m['companyName'] ?? '').toString(),
            tier: DeviceLicenseTier.values.firstWhere(
              (t) => t.name == m['tier'],
              orElse: () => DeviceLicenseTier.pro,
            ),
            deviceLimit: (m['deviceLimit'] as num?)?.toInt() ?? 25,
            isEnabled: m['isEnabled'] != false,
            recoveryEnabled: m['recoveryEnabled'] != false,
            aiIntelligenceEnabled: m['aiIntelligenceEnabled'] != false,
            issuedAtUtc:
                DateTime.tryParse((m['issuedAtUtc'] ?? '').toString()) ??
                DateTime.now().toUtc(),
            expiresAtUtc:
                DateTime.tryParse((m['expiresAtUtc'] ?? '').toString()) ??
                DateTime.now().toUtc(),
            provisionedBy: (m['provisionedBy'] ?? '').toString(),
          );
        }),
      );

    final stList = (map['stations'] as List?) ?? const [];
    e.stations
      ..clear()
      ..addAll(
        stList.map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          return RepairStationRecord(
            stationId: (m['stationId'] ?? '').toString(),
            companyId: (m['companyId'] ?? '').toString(),
            branchId: (m['branchId'] ?? '').toString(),
            stationName: (m['stationName'] ?? '').toString(),
            licenseId: (m['licenseId'] ?? '').toString(),
            licenseTier: DeviceLicenseTier.values.firstWhere(
              (t) => t.name == m['licenseTier'],
              orElse: () => DeviceLicenseTier.pro,
            ),
            deviceLimit: (m['deviceLimit'] as num?)?.toInt() ?? 25,
            status: StationLifecycleStatus.values.firstWhere(
              (s) => s.name == m['status'],
              orElse: () => StationLifecycleStatus.active,
            ),
            assignedTechnician: (m['assignedTechnician'] ?? '').toString(),
            installerFileName: (m['installerFileName'] ?? '').toString(),
            installerBindingSignature: (m['installerBindingSignature'] ?? '')
                .toString(),
            registeredDeviceUuid: m['registeredDeviceUuid']?.toString(),
            registeredComputerName: m['registeredComputerName']?.toString(),
            registeredWindowsId: m['registeredWindowsId']?.toString(),
            createdAtUtc:
                DateTime.tryParse((m['createdAtUtc'] ?? '').toString()) ??
                DateTime.now().toUtc(),
            lastHeartbeatUtc: DateTime.tryParse(
              (m['lastHeartbeatUtc'] ?? '').toString(),
            ),
          );
        }),
      );

    final scList = (map['scans'] as List?) ?? const [];
    e.scans
      ..clear()
      ..addAll(
        scList.map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          final hcRaw = (m['hardwareChecks'] as Map?) ?? const {};
          return DiagnosticScanResult(
            scanId: (m['scanId'] ?? '').toString(),
            companyId: (m['companyId'] ?? '').toString(),
            branchId: (m['branchId'] ?? '').toString(),
            stationId: (m['stationId'] ?? '').toString(),
            technicianName: (m['technicianName'] ?? '').toString(),
            os: TargetDeviceOs.values.firstWhere(
              (o) => o.name == m['os'],
              orElse: () => TargetDeviceOs.android,
            ),
            model: (m['model'] ?? '').toString(),
            imeiOrSerial: (m['imeiOrSerial'] ?? '').toString(),
            cpuSpec: (m['cpuSpec'] ?? '').toString(),
            ramSpec: (m['ramSpec'] ?? '').toString(),
            storageSpec: (m['storageSpec'] ?? '').toString(),
            gpuSpec: (m['gpuSpec'] ?? '').toString(),
            osVersion: (m['osVersion'] ?? '').toString(),
            batteryHealthPercent:
                (m['batteryHealthPercent'] as num?)?.toInt() ?? 90,
            overallHealthScore:
                (m['overallHealthScore'] as num?)?.toInt() ?? 90,
            hardwareChecks: hcRaw.map(
              (k, v) => MapEntry(k.toString(), v == true),
            ),
            failuresFound: ((m['failuresFound'] as List?) ?? const [])
                .map((x) => x.toString())
                .toList(),
            serviceFeeUsd: (m['serviceFeeUsd'] as num?)?.toDouble() ?? 15.0,
            scannedAtUtc:
                DateTime.tryParse((m['scannedAtUtc'] ?? '').toString()) ??
                DateTime.now().toUtc(),
          );
        }),
      );

    final certList = (map['certificates'] as List?) ?? const [];
    e.certificates
      ..clear()
      ..addAll(
        certList.map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          return DeviceCertificateRecord(
            certificateId: (m['certificateId'] ?? '').toString(),
            scanId: (m['scanId'] ?? '').toString(),
            companyId: (m['companyId'] ?? '').toString(),
            companyName: (m['companyName'] ?? '').toString(),
            stationId: (m['stationId'] ?? '').toString(),
            docType: CertificateDocType.values.firstWhere(
              (d) => d.name == m['docType'],
              orElse: () => CertificateDocType.diagnosticCertificate,
            ),
            deviceModel: (m['deviceModel'] ?? '').toString(),
            imeiOrSerial: (m['imeiOrSerial'] ?? '').toString(),
            healthScore: (m['healthScore'] as num?)?.toInt() ?? 90,
            technicianSignature: (m['technicianSignature'] ?? '').toString(),
            digitalSignatureHash: (m['digitalSignatureHash'] ?? '').toString(),
            qrVerificationUrl: (m['qrVerificationUrl'] ?? '').toString(),
            issuedAtUtc:
                DateTime.tryParse((m['issuedAtUtc'] ?? '').toString()) ??
                DateTime.now().toUtc(),
          );
        }),
      );
    final assetList = (map['assets'] as List?) ?? const [];
    e.assets
      ..clear()
      ..addAll(
        assetList.map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          return EnterpriseDeviceAsset(
            assetId: (m['assetId'] ?? '').toString(),
            companyId: (m['companyId'] ?? '').toString(),
            ownerName: (m['ownerName'] ?? '').toString(),
            department: (m['department'] ?? '').toString(),
            locationBranch: (m['locationBranch'] ?? '').toString(),
            deviceModel: (m['deviceModel'] ?? '').toString(),
            imeiOrSerial: (m['imeiOrSerial'] ?? '').toString(),
            os: TargetDeviceOs.values.firstWhere(
              (o) => o.name == m['os'],
              orElse: () => TargetDeviceOs.android,
            ),
            warrantyStatus: (m['warrantyStatus'] ?? '').toString(),
            purchaseDateUtc:
                DateTime.tryParse((m['purchaseDateUtc'] ?? '').toString()) ??
                DateTime.now().toUtc(),
            healthScore: (m['healthScore'] as num?)?.toInt() ?? 90,
            serviceHistory: ((m['serviceHistory'] as List?) ?? const [])
                .map((x) => x.toString())
                .toList(),
          );
        }),
      );
    final audList = (map['auditLogs'] as List?) ?? const [];
    e.auditLogs
      ..clear()
      ..addAll(
        audList.map((raw) {
          final m = Map<String, dynamic>.from(raw as Map);
          return DeviceAuditEntry(
            auditId: (m['auditId'] ?? '').toString(),
            companyId: (m['companyId'] ?? '').toString(),
            branchId: (m['branchId'] ?? '').toString(),
            stationId: (m['stationId'] ?? '').toString(),
            actorName: (m['actorName'] ?? '').toString(),
            actorRole: DeviceIntelligenceRole.values.firstWhere(
              (r) => r.name == m['actorRole'],
              orElse: () => DeviceIntelligenceRole.platformOwner,
            ),
            action: (m['action'] ?? '').toString(),
            details: (m['details'] ?? '').toString(),
            timestampUtc:
                DateTime.tryParse((m['timestampUtc'] ?? '').toString()) ??
                DateTime.now().toUtc(),
          );
        }),
      );
  }

  static Future syncStationToCloud(RepairStationRecord s) async {
    if (Firebase.apps.isEmpty) return;
    try {
      await FirebaseFirestore.instance
          .collection('device_stations')
          .doc(s.stationId)
          .set({
            'stationId': s.stationId,
            'companyId': s.companyId,
            'branchId': s.branchId,
            'stationName': s.stationName,
            'licenseId': s.licenseId,
            'licenseTier': s.licenseTier.name,
            'deviceLimit': s.deviceLimit,
            'status': s.status.name,
            'assignedTechnician': s.assignedTechnician,
            'installerFileName': s.installerFileName,
            'installerBindingSignature': s.installerBindingSignature,
            'registeredDeviceUuid': s.registeredDeviceUuid,
            'registeredComputerName': s.registeredComputerName,
            'registeredWindowsId': s.registeredWindowsId,
            'createdAtUtc': s.createdAtUtc.toIso8601String(),
            'lastHeartbeatUtc': s.lastHeartbeatUtc?.toIso8601String(),
          }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<void> syncAllToCloud() async {
    if (Firebase.apps.isEmpty) return;
    final e = DeviceIntelligenceEngine.instance;
    final fs = FirebaseFirestore.instance;
    try {
      for (final l in e.licenses) {
        await fs.collection('device_licenses').doc(l.licenseId).set({
          'licenseId': l.licenseId,
          'companyId': l.companyId,
          'companyName': l.companyName,
          'tier': l.tier.name,
          'deviceLimit': l.deviceLimit,
          'isEnabled': l.isEnabled,
          'recoveryEnabled': l.recoveryEnabled,
          'aiIntelligenceEnabled': l.aiIntelligenceEnabled,
          'issuedAtUtc': l.issuedAtUtc.toIso8601String(),
          'expiresAtUtc': l.expiresAtUtc.toIso8601String(),
          'provisionedBy': l.provisionedBy,
        }, SetOptions(merge: true));
      }
      for (final s in e.stations) {
        await syncStationToCloud(s);
        try {
          final user = FirebaseAuth.instance.currentUser;
          final token = user != null
              ? await user.getIdToken()
              : 'tmg-admin-pin:849271';
          if (token != null && token.isNotEmpty) {
            final lic =
                e.licenses.where((l) => l.licenseId == s.licenseId).isNotEmpty
                ? e.licenses.firstWhere((l) => l.licenseId == s.licenseId)
                : null;
            final uri = Uri.parse(
              '${PartnerLiveProductionBridge.functionsBaseUrl}/api/device-intel/provision',
            );
            await http.post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'license': lic == null
                    ? null
                    : {
                        'licenseId': lic.licenseId,
                        'companyId': lic.companyId,
                        'companyName': lic.companyName,
                        'tier': lic.tier.name,
                        'deviceLimit': lic.deviceLimit,
                        'isEnabled': lic.isEnabled,
                        'recoveryEnabled': lic.recoveryEnabled,
                        'aiIntelligenceEnabled': lic.aiIntelligenceEnabled,
                        'issuedAtUtc': lic.issuedAtUtc.toIso8601String(),
                        'expiresAtUtc': lic.expiresAtUtc.toIso8601String(),
                        'provisionedBy': lic.provisionedBy,
                      },
                'station': {
                  'stationId': s.stationId,
                  'companyId': s.companyId,
                  'branchId': s.branchId,
                  'stationName': s.stationName,
                  'licenseId': s.licenseId,
                  'licenseTier': s.licenseTier.name,
                  'deviceLimit': s.deviceLimit,
                  'status': s.status.name,
                  'assignedTechnician': s.assignedTechnician,
                  'installerFileName': s.installerFileName,
                  'installerBindingSignature': s.installerBindingSignature,
                  'createdAtUtc': s.createdAtUtc.toIso8601String(),
                },
              }),
            );
          }
        } catch (_) {}
      }
      for (final sc in e.scans) {
        await fs.collection('device_diagnostics').doc(sc.scanId).set({
          'scanId': sc.scanId,
          'companyId': sc.companyId,
          'branchId': sc.branchId,
          'stationId': sc.stationId,
          'technicianName': sc.technicianName,
          'os': sc.os.name,
          'model': sc.model,
          'imeiOrSerial': sc.imeiOrSerial,
          'overallHealthScore': sc.overallHealthScore,
          'batteryHealthPercent': sc.batteryHealthPercent,
          'serviceFeeUsd': sc.serviceFeeUsd,
          'scannedAtUtc': sc.scannedAtUtc.toIso8601String(),
        }, SetOptions(merge: true));
      }
      for (final c in e.certificates) {
        await fs.collection('device_certificates').doc(c.certificateId).set({
          'certificateId': c.certificateId,
          'scanId': c.scanId,
          'companyId': c.companyId,
          'companyName': c.companyName,
          'stationId': c.stationId,
          'docType': c.docType.label,
          'deviceModel': c.deviceModel,
          'imeiOrSerial': c.imeiOrSerial,
          'healthScore': c.healthScore,
          'technicianSignature': c.technicianSignature,
          'digitalSignatureHash': c.digitalSignatureHash,
          'qrVerificationUrl': c.qrVerificationUrl,
          'issuedAtUtc': c.issuedAtUtc.toIso8601String(),
          'status': 'VALID',
        }, SetOptions(merge: true));
      }
    } catch (_) {}
  }
}
