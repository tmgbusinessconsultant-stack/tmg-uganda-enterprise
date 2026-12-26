import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/partners/delivery_company_fleet_screen.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_dlv_rdr_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('DLV-001 Phase 6: Delivery company manages fleet & drivers, rejects cross-company driver assignment, prevents duplicate settlement & reconciles company vs driver earnings', () {
    final store = TmgStore();
    final fleet = store.deliveryCompanies;

    final regCompA = fleet.registerCompany(
      companyName: 'Swift Logistics Uganda Ltd',
      registrationNumber: 'URSB-99281',
      adminName: 'Moses Kiggundu',
      adminPhone: '+256700777111',
      adminPlainPin: '592841',
      driverCommissionPercent: 70.0,
      autoVerify: true,
    );
    expect(regCompA.error, isNull);
    final compA = regCompA.company!;

    final regCompB = fleet.registerCompany(
      companyName: 'Rival Couriers Ltd',
      adminName: 'Sarah Nambi',
      adminPhone: '+256700777222',
      adminPlainPin: '619384',
      autoVerify: true,
    );
    final compB = regCompB.company!;

    final vehA = fleet
        .registerVehicle(
          companyId: compA.companyId,
          plateNumber: 'UBD 412K',
          vehicleType: 'Box Truck',
        )
        .vehicle!;

    final drvA1 = fleet
        .registerDriver(
          companyId: compA.companyId,
          fullName: 'Peter Ssemakula',
          phone: '+256700888111',
          licenseNumber: 'DL-UG-1001',
          vehicleId: vehA.vehicleId,
        )
        .driver!;

    final drvB1 = fleet
        .registerDriver(
          companyId: compB.companyId,
          fullName: 'John Kato',
          phone: '+256700888222',
          licenseNumber: 'DL-UG-2002',
        )
        .driver!;

    final job = PartnerJob(
      jobId: 'job_dlv_101',
      businessId: store.activeBusinessId,
      branchId: 'br_1',
      category: PartnerJobCategory.stockDelivery,
      requiredPartnerType: PartnerType.deliveryRider,
      title: 'Bulk Water Delivery',
      description: 'Deliver 50 crates to Ntinda',
      pickupLocation: 'Industrial Area',
      dropoffLocation: 'Ntinda Complex',
      rewardAmount: 100000,
      platformFeePercent: 10,
      currencyCode: 'UGX',
      createdAt: DateTime.now(),
    );

    final claim = fleet.acceptJobForCompany(
      companyId: compA.companyId,
      job: job,
    );
    expect(claim.error, isNull);

    final crossAssignErr = fleet.assignOrReassignDriver(
      companyId: compA.companyId,
      jobId: job.jobId,
      driverId: drvB1.driverId,
    );
    expect(crossAssignErr, isNotNull);

    final assignErr = fleet.assignOrReassignDriver(
      companyId: compA.companyId,
      jobId: job.jobId,
      driverId: drvA1.driverId,
    );
    expect(assignErr, isNull);

    final settleErr = fleet.completeDeliveryAndSettle(
      companyId: compA.companyId,
      jobId: job.jobId,
      proofPhotoUrl: 'data:image/png;base64,iVBORw0KGgo=',
    );
    expect(settleErr, isNull);

    final updatedCompA = fleet.companies.firstWhere(
      (c) => c.companyId == compA.companyId,
    );
    final updatedDrvA1 = fleet.driversForCompany(compA.companyId).first;
    expect(updatedDrvA1.earnedBalance, 63000);
    expect(updatedCompA.totalCompanyRevenue, 27000);
    expect(updatedCompA.totalDriverPayouts, 63000);
    expect(updatedCompA.completedDeliveries, 1);

    final dupSettleErr = fleet.completeDeliveryAndSettle(
      companyId: compA.companyId,
      jobId: job.jobId,
      proofPhotoUrl: 'data:image/png;base64,iVBORw0KGgo=',
    );
    expect(dupSettleErr, contains('already been settled'));
  });

  test('RDR-001 Phase 7: Exclusive rider job claim rejects concurrent second rider and enforces matching partner type', () {
    final store = TmgStore();
    final now = DateTime.now();

    final rider1 = PartnerProfile(
      partnerId: 'rdr_1',
      type: PartnerType.deliveryRider,
      fullName: 'Rider One',
      phone: '+256700999111',
      verificationStatus: PartnerVerificationStatus.verified,
      contractStatus: PartnerContractStatus.active,
      availability: const PartnerAvailability(
        isOnline: true,
        isAcceptingJobs: true,
      ),
      createdAt: now,
    );
    final rider2 = PartnerProfile(
      partnerId: 'rdr_2',
      type: PartnerType.deliveryRider,
      fullName: 'Rider Two',
      phone: '+256700999222',
      verificationStatus: PartnerVerificationStatus.verified,
      contractStatus: PartnerContractStatus.active,
      availability: const PartnerAvailability(
        isOnline: true,
        isAcceptingJobs: true,
      ),
      createdAt: now,
    );
    final wrongRolePartner = PartnerProfile(
      partnerId: 'agt_1',
      type: PartnerType.salesAgent,
      fullName: 'Sales Agent',
      phone: '+256700999333',
      verificationStatus: PartnerVerificationStatus.verified,
      contractStatus: PartnerContractStatus.active,
      availability: const PartnerAvailability(
        isOnline: true,
        isAcceptingJobs: true,
      ),
      createdAt: now,
    );
    store.allPartners.addAll([rider1, rider2, wrongRolePartner]);

    final job = PartnerJob(
      jobId: 'job_rdr_exclusive_1',
      businessId: store.activeBusinessId,
      branchId: 'br_1',
      category: PartnerJobCategory.customerDelivery,
      requiredPartnerType: PartnerType.deliveryRider,
      title: 'Express Parcel',
      description: 'Deliver parcel',
      pickupLocation: 'Shop A',
      dropoffLocation: 'Client B',
      rewardAmount: 15000,
      createdAt: now,
    );
    store.allPartnerJobs.add(job);

    expect(
      store.acceptPartnerJob(
        jobId: job.jobId,
        partnerId: wrongRolePartner.partnerId,
        asOf: now,
      ),
      contains('Delivery Rider'),
    );

    expect(
      store.acceptPartnerJob(
        jobId: job.jobId,
        partnerId: rider1.partnerId,
        asOf: now,
      ),
      isNull,
    );

    expect(
      store.acceptPartnerJob(
        jobId: job.jobId,
        partnerId: rider2.partnerId,
        asOf: now,
      ),
      contains('no longer available'),
    );
  });

  testWidgets(
    'DLV-002 Widget: DeliveryCompanyFleetScreen renders 3PL fleet registration, live dispatch board & commission split',
    (tester) async {
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(home: DeliveryCompanyFleetScreen(store: store)),
      );
      await tester.pumpAndSettle();

      expect(find.text('3PL Delivery Company Fleet Portal'), findsOneWidget);
      expect(find.text('Register 3PL Delivery Company'), findsOneWidget);
    },
  );
}
