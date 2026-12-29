import 'dart:math' as math;

import '../assets/enterprise_asset_lifecycle_engine.dart';
import '../hr/enterprise_hr_workforce_engine.dart';
import '../security/audit_log_service.dart';

class FieldInspectionLog {
  final String inspectionId;
  final String businessId;
  final String assetTag;
  final String inspectorName;
  final bool passedChecklist;
  final String notes;
  final double latitude;
  final double longitude;
  final DateTime inspectedAtUtc;

  const FieldInspectionLog({
    required this.inspectionId,
    required this.businessId,
    required this.assetTag,
    required this.inspectorName,
    required this.passedChecklist,
    required this.notes,
    required this.latitude,
    required this.longitude,
    required this.inspectedAtUtc,
  });
}

/// Phase 11.8 (v3.88.0): Mobile Field Workforce, GPS Geo-Fenced Check-In & QR Asset Inspection
class MobileFieldWorkforceEngine {
  static final List<FieldInspectionLog> _inspections = <FieldInspectionLog>[];

  static List<FieldInspectionLog> inspectionsFor(String businessId) =>
      _inspections.where((i) => i.businessId == businessId.trim()).toList();

  /// Haversine distance in meters between worker GPS coordinates and branch site coordinates.
  static double distanceMeters({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return double.parse((r * c).toStringAsFixed(1));
  }

  /// Verifies worker is within allowed geofence radius (default 250m) before clocking in.
  static Future<AttendanceLogEntry?> geoFencedClockIn({
    required String businessId,
    required String branchId,
    required String workerId,
    required String workerName,
    required double workerLat,
    required double workerLng,
    required double siteLat,
    required double siteLng,
    double maxRadiusMeters = 250.0,
  }) async {
    final dist = distanceMeters(
      lat1: workerLat,
      lon1: workerLng,
      lat2: siteLat,
      lon2: siteLng,
    );
    if (dist > maxRadiusMeters) {
      await AuditLogService.record(
        businessId: businessId,
        actorName: workerName,
        actorRole: 'FIELD_WORKER',
        action: 'GEOFENCE_CLOCKIN_REJECTED',
        details:
            '$workerName outside site radius (${dist}m > ${maxRadiusMeters}m)',
      );
      return null;
    }
    return EnterpriseHrWorkforceEngine.clockIn(
      businessId: businessId,
      branchId: branchId,
      workerId: workerId,
      workerName: workerName,
    );
  }

  /// Executes mobile QR/NFC asset inspection & automatically logs service if defect found.
  static Future<FieldInspectionLog> submitQrAssetInspection({
    required String businessId,
    required String assetTag,
    required String inspectorName,
    required bool passedChecklist,
    required String notes,
    required double latitude,
    required double longitude,
  }) async {
    final now = DateTime.now().toUtc();
    final log = FieldInspectionLog(
      inspectionId: 'INSP-${now.microsecondsSinceEpoch}',
      businessId: businessId.trim(),
      assetTag: assetTag.trim(),
      inspectorName: inspectorName.trim(),
      passedChecklist: passedChecklist,
      notes: notes.trim(),
      latitude: latitude,
      longitude: longitude,
      inspectedAtUtc: now,
    );
    _inspections.insert(0, log);

    final matchingAssets = EnterpriseAssetLifecycleEngine.assetsForBusiness(
      businessId,
    ).where((a) => a.assetTag == assetTag.trim());
    if (matchingAssets.isNotEmpty) {
      await EnterpriseAssetLifecycleEngine.logMaintenanceService(
        businessId: businessId,
        assetId: matchingAssets.first.id,
        technicianName: inspectorName,
        notes:
            'QR Field Inspection [${passedChecklist ? "PASS" : "DEFECT"}]: $notes',
      );
    }

    await AuditLogService.record(
      businessId: businessId,
      actorName: inspectorName,
      actorRole: 'FIELD_TECHNICIAN',
      action: 'QR_ASSET_INSPECTED',
      details:
          'Inspected $assetTag (${passedChecklist ? "PASS" : "DEFECT"}) at ($latitude, $longitude)',
    );
    return log;
  }

  static void resetForTesting() {
    _inspections.clear();
  }
}
