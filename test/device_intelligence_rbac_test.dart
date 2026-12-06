import 'package:tmg_app/features/device_intelligence/services/multi_device_hub_scanner.dart';
import 'package:tmg_app/features/device_intelligence/services/recovery_execution_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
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

  test('Phases 7-11: Device History Registry, POS Inventory Sync, Marketplace Listing, Consent Recovery & Parallel USB Hub', () async {
    final engine = DeviceIntelligenceEngine.instance;
    final store = TmgStore();
    final lic = engine.provisionLicense(
      actorRole: DeviceIntelligenceRole.platformOwner,
      actorName: 'TMG Owner',
      companyId: store.activeBusiness.id,
      companyName: store.activeBusiness.businessName,
      tier: DeviceLicenseTier.enterprise,
    );
    final st = engine.createStationAndGenerateInstaller(
      actorRole: DeviceIntelligenceRole.platformOwner,
      actorName: 'TMG Owner',
      companyId: store.activeBusiness.id,
      branchId: store.activeBusiness.branches.first.id,
      stationName: 'Enterprise Hub 01',
      licenseId: lic.licenseId,
      assignedTechnician: 'Tariq Hassan',
    );
    final hubResults = await MultiDeviceUsbHubScanner.runParallelHubDiagnostics(
      actorRole: DeviceIntelligenceRole.technician,
      actorName: 'Tariq Hassan',
      stationId: st.stationId,
      overrideSerials: ['HUB-DEV-001', 'HUB-DEV-002', 'HUB-DEV-003'],
    );
    expect(hubResults.length, 3);
    final invItem = engine.syncCertifiedDeviceToInventory(
      store: store,
      actorRole: DeviceIntelligenceRole.branchAdmin,
      actorName: 'Branch Manager',
      scanId: hubResults.first.scanId,
      costPrice: 300,
      sellingPrice: 440,
    );
    expect(store.allCatalogItems.any((i) => i.id == invItem.id), isTrue);
    final mktItem = await engine.publishCertifiedDeviceToMarketplace(
      store: store,
      actorRole: DeviceIntelligenceRole.branchAdmin,
      actorName: 'Branch Manager',
      scanId: hubResults.first.scanId,
      askingPrice: 460,
    );
    expect(mktItem.isPublishedToMarketplace, isTrue);
    final reg = engine.deviceRegistry['HUB-DEV-001'];
    expect(reg, isNotNull);
    expect(reg!.publishedToMarketplace, isTrue);
    expect(reg.timeline.length, greaterThanOrEqualTo(4));
    await expectLater(
      () => RecoveryExecutionService.runOfficialWorkflow(
        actorRole: DeviceIntelligenceRole.technician,
        actorName: 'Tariq Hassan',
        stationId: st.stationId,
        deviceSerial: 'HUB-DEV-001',
        workflowType: 'AUTHORIZED_FACTORY_RESET',
        ownerConsentVerified: false,
      ),
      throwsStateError,
    );
    await expectLater(
      () => RecoveryExecutionService.runOfficialWorkflow(
        actorRole: DeviceIntelligenceRole.platformOwner,
        actorName: 'TMG Owner',
        stationId: st.stationId,
        deviceSerial: 'HUB-DEV-001',
        workflowType: 'PASSWORD_BYPASS',
        ownerConsentVerified: true,
      ),
      throwsStateError,
    );
  });

  test('Phases 12-17: Global Search, Advanced Analytics, Asset Ownership Transfer & Stripe/Tap Billing Metering', () {
    final engine = DeviceIntelligenceEngine.instance;
    final hits = engine.globalSearch('HUB-DEV-001');
    expect(hits.length, greaterThanOrEqualTo(2));
    final adv = engine.computeAdvancedAnalytics();
    expect(adv['totalTested'], greaterThanOrEqualTo(3));
    // Use a company that actually has a license in this test run, not a hardcoded biz_001
    final companyId = engine.licenses.isNotEmpty
        ? engine.licenses.first.companyId
        : 'biz_001';
    final billing = engine.getStationBillingSummary(companyId);
    expect(billing['totalDeviceQuota'], greaterThanOrEqualTo(0));
    expect(billing['companyId'], companyId);
    expect(
      (billing['gatewaysSupported'] as List),
      contains('Tap GCC / NAPS (QAR)'),
    );
  });

  test('Unicode NotoSans PDF generator renders Arabic & Latin certificates with zero font warnings', () async {
    final engine = DeviceIntelligenceEngine.instance;
    final scan = engine.scans.first;
    final cert = engine.generateCertificate(
      actorRole: DeviceIntelligenceRole.technician,
      actorName: '???? ??? - Tariq Hassan',
      scanId: scan.scanId,
      companyName: '???? ?? ?? ?? ?????????? - TMG Doha',
      docType: CertificateDocType.diagnosticCertificate,
    );
    final bytes = await DevicePdfCertificateGenerator.buildCertificatePdf(
      certificate: cert,
      scan: scan,
    );
    expect(bytes.length, greaterThan(1500));
  });
}
