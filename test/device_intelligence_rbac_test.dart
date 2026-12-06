import 'package:tmg_app/features/device_intelligence/connectors/device_hardware_probe_hub.dart';
import 'package:tmg_app/features/device_intelligence/services/pdf_certificate_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/device_intelligence/domain/device_intelligence_models.dart';
import 'package:tmg_app/features/device_intelligence/services/device_intelligence_engine.dart';

void main() {
  test('TMG Device Intelligence enforces RBAC, bound station activation, diagnostics, QR certs & audit logs', () {
    final engine = DeviceIntelligenceEngine.instance;

    expect(
      () => engine.provisionLicense(
        actorRole: DeviceIntelligenceRole.technician,
        actorName: 'Tech A',
        companyId: 'biz_qa_01',
        companyName: 'Doha Telecom Repair',
        tier: DeviceLicenseTier.pro,
      ),
      throwsStateError,
    );
    expect(
      () => engine.provisionLicense(
        actorRole: DeviceIntelligenceRole.branchAdmin,
        actorName: 'Branch Admin A',
        companyId: 'biz_qa_01',
        companyName: 'Doha Telecom Repair',
        tier: DeviceLicenseTier.pro,
      ),
      throwsStateError,
    );

    final lic = engine.provisionLicense(
      actorRole: DeviceIntelligenceRole.platformOwner,
      actorName: 'TMG Owner',
      companyId: 'biz_qa_01',
      companyName: 'Doha Telecom Repair',
      tier: DeviceLicenseTier.pro,
    );
    expect(lic.deviceLimit, 25);

    final station = engine.createStationAndGenerateInstaller(
      actorRole: DeviceIntelligenceRole.platformOwner,
      actorName: 'TMG Owner',
      companyId: 'biz_qa_01',
      branchId: 'br_doha_1',
      stationName: 'Doha Branch Repair 01',
      licenseId: lic.licenseId,
      assignedTechnician: 'Tariq Hassan',
    );
    expect(
      station.installerFileName,
      'TMG_Device_Studio_Doha_Branch_Repair_01.exe',
    );

    expect(
      () => engine.activateStationInstallation(
        companyId: 'biz_qa_01',
        stationId: station.stationId,
        licenseId: lic.licenseId,
        bindingSignature: 'TAMPERED_SIG',
        deviceUuid: 'UUID-001',
        computerName: 'BENCH-01',
        windowsId: 'WIN-001',
      ),
      throwsStateError,
    );

    final activated = engine.activateStationInstallation(
      companyId: 'biz_qa_01',
      stationId: station.stationId,
      licenseId: lic.licenseId,
      bindingSignature: station.installerBindingSignature,
      deviceUuid: 'UUID-001',
      computerName: 'BENCH-01',
      windowsId: 'WIN-001',
    );
    expect(activated.isActivated, isTrue);

    final scan = engine.recordDiagnosticScan(
      actorRole: DeviceIntelligenceRole.technician,
      actorName: 'Tariq Hassan',
      stationId: station.stationId,
      os: TargetDeviceOs.android,
      model: 'Samsung Galaxy S24 Ultra',
      imeiOrSerial: '358910482910442',
      cpuSpec: 'Snapdragon 8 Gen 3',
      ramSpec: '12 GB',
      storageSpec: '512 GB',
      gpuSpec: 'Adreno 750',
      osVersion: 'Android 15',
      batteryHealthPercent: 95,
      hardwareChecks: {
        'Touch Screen': true,
        'Display': true,
        'Battery': true,
        'WiFi': true,
      },
    );
    expect(scan.overallHealthScore, 98);

    final cert = engine.generateCertificate(
      actorRole: DeviceIntelligenceRole.technician,
      actorName: 'Tariq Hassan',
      scanId: scan.scanId,
      companyName: 'Doha Telecom Repair',
      docType: CertificateDocType.diagnosticCertificate,
    );
    expect(cert.qrVerificationUrl, contains(cert.certificateId));

    final asset = engine.registerDeviceAsAsset(
      actorRole: DeviceIntelligenceRole.branchAdmin,
      actorName: 'Branch Manager',
      scanId: scan.scanId,
      ownerName: 'Al Rayyan Logistics',
      department: 'Delivery Fleet',
      locationBranch: 'Doha West Bay',
    );
    expect(asset.imeiOrSerial, '358910482910442');

    engine.controlStation(
      actorRole: DeviceIntelligenceRole.platformOwner,
      actorName: 'TMG Owner',
      stationId: station.stationId,
      command: 'LOCK',
    );
    expect(
      () => engine.recordDiagnosticScan(
        actorRole: DeviceIntelligenceRole.technician,
        actorName: 'Tariq Hassan',
        stationId: station.stationId,
        os: TargetDeviceOs.ios,
        model: 'iPhone 16 Pro',
        imeiOrSerial: 'IMEI-999',
        cpuSpec: 'A18 Pro',
        ramSpec: '8 GB',
        storageSpec: '256 GB',
        gpuSpec: 'Apple GPU',
        osVersion: 'iOS 18',
        batteryHealthPercent: 99,
        hardwareChecks: {'Display': true},
      ),
      throwsStateError,
    );
    expect(engine.auditLogs.length, greaterThanOrEqualTo(6));
  });

  test('TMG Device Intelligence builds valid QR PDF certificates & exposes 6 multi-OS connectors', () async {
    expect(DeviceHardwareProbeHub.connectors.length, 6);
    final engine = DeviceIntelligenceEngine.instance;
    if (engine.scans.isNotEmpty && engine.certificates.isNotEmpty) {
      final pdfBytes = await DevicePdfCertificateGenerator.buildCertificatePdf(
        certificate: engine.certificates.first,
        scan: engine.scans.first,
      );
      expect(pdfBytes.length, greaterThan(500));
    }
  });
}
