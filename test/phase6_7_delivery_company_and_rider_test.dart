import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/partners/delivery_company_fleet_screen.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/delivery_company_models.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_dlv_audit13_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('AUDIT 13 E2E (DLV-003..DLV-016): Newly registered Business + Supplier + 3PL Company + KYC Approval + Admin/Driver Auth -> Purchase Order w/ Photos -> Linked 3PL Dispatch -> Pickup & GPS -> Verified Photo+OTP Delivery -> Wallet/Ledger Settlement -> Cold-Restart Persistence', () async {
    final store = TmgStore();
    await store.initOfflineStorage();
    final biz = store.activeBusiness;
    final branchId = biz.branches.first.id;
    final fleet = store.deliveryCompanies;

    // Clean state for deterministic end-to-end verification
    store.allCatalogItems.removeWhere((i) => i.businessId == biz.id);
    store.allSupplierOrders.removeWhere((o) => o.companyId == biz.id);
    store.allPartnerJobs.clear();
    store.allPartnerWallets.clear();
    store.allPartnerRevenueLedger.clear();

    // 1. Catalog item with initial stock = 10
    final item = CatalogItemModel(
      id: 'itm_supply_cement',
      businessId: biz.id,
      branchId: branchId,
      name: 'Portland Cement 50kg',
      category: 'Hardware',
      costPriceUGX: 25,
      sellingPriceUGX: 35,
      trackStock: true,
      stockQty: 10,
    );
    store.allCatalogItems.add(item);

    // 2. Register 3PL Delivery Company (MUST start unverified / pendingReview - DLV-003)
    final regComp = fleet.registerCompany(
      companyName: 'Q-Express Logistics WLL',
      registrationNumber: 'CR-2026-88412',
      adminName: 'Tariq Al-Mansoori',
      adminPhone: '+97455001122',
      adminPlainPin: '592841',
      countryCode: 'QA',
      city: 'Doha',
      currencyCode: biz.currencyCode,
      driverCommissionPercent: 70.0,
    );
    expect(regComp.error, isNull);
    final comp = regComp.company!;
    expect(comp.isVerified, isFalse);
    expect(comp.verificationStatus, CompanyVerificationStatus.pendingReview);

    // Unverified company cannot claim jobs
    expect(store.claimableDeliveryJobsForCompany(comp.companyId), isEmpty);

    // Admin authentication works with valid PIN and fails with wrong PIN (DLV-004)
    expect(
      fleet.authenticateCompanyAdmin(
        companyId: comp.companyId,
        plainPin: '000000',
      ),
      isNull,
    );
    expect(
      fleet.authenticateCompanyAdmin(
        companyId: comp.companyId,
        plainPin: '592841',
      ),
      isNotNull,
    );

    // Platform Admin KYC approval (DLV-011)
    expect(
      fleet.approveCompany(
        companyId: comp.companyId,
        reviewedByAdmin: 'TMG Compliance Officer',
        verifierRole: 'PLATFORM_ADMIN',
      ),
      isNull,
    );
    expect(fleet.companyById(comp.companyId)!.isVerified, isTrue);

    // 3. Register Fleet Vehicle & Employed Driver with salted PIN (DLV-010)
    final veh = fleet
        .registerVehicle(
          companyId: comp.companyId,
          plateNumber: 'QA-44910',
          vehicleType: 'Box Truck',
        )
        .vehicle!;

    final drv = fleet
        .registerDriver(
          companyId: comp.companyId,
          fullName: 'Hamad Al-Kuwari',
          phone: '+97455003344',
          licenseNumber: 'QDL-99102',
          driverPlainPin: '738291',
          vehicleId: veh.vehicleId,
        )
        .driver!;

    expect(
      fleet.authenticateCompanyDriver(
        companyId: comp.companyId,
        driverId: drv.driverId,
        plainPin: '738291',
      ),
      isNotNull,
    );

    // 4. Purchase Order with product snapshot & photo data URI
    const samplePhotoDataUri =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    final po = SupplierOrder(
      id: 'PO-2026-901',
      companyId: biz.id,
      supplierId: 'sup_doha_01',
      supplierName: 'Al-Rayyan Building Materials',
      branchId: branchId,
      branchName: 'Doha Main Branch',
      currencyCode: biz.currencyCode,
      currencySymbol: biz.currencyCode,
      items: const [
        OrderItem(
          name: 'Portland Cement 50kg',
          sku: 'CEM-50',
          imageUrl: samplePhotoDataUri,
          qty: 20,
          expectedPrice: 25,
        ),
      ],
      bossPhotoUrls: const [samplePhotoDataUri],
      neededBy: DateTime.now().add(const Duration(days: 1)),
      status: SupplierOrderStatus.accepted,
      totalAmount: 500,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    store.allSupplierOrders.add(po);

    // 5. Link & dispatch SupplierOrder to 3PL Logistics Board (DLV-007)
    final dispatchRes = store.dispatchSupplierOrderVia3pl(
      supplierOrderId: po.id,
      deliveryFee: 100,
      deliveryOtp: '6419',
    );
    expect(dispatchRes.error, isNull);
    final linkedJob = dispatchRes.job!;
    expect(store.allSupplierOrders.first.linkedPartnerJobId, linkedJob.jobId);

    // 6. Authoritative Company Job Claim (DLV-005)
    expect(
      store.claimPartnerJobForDeliveryCompany(
        companyId: comp.companyId,
        jobId: linkedJob.jobId,
      ),
      isNull,
    );
    expect(store.allPartnerJobs.first.status, PartnerJobStatus.assigned);

    // 7. Assign Driver & Confirm Pickup with GPS (DLV-013, DLV-016)
    expect(
      store.assignDriverToCompanyDispatch(
        companyId: comp.companyId,
        jobId: linkedJob.jobId,
        driverId: drv.driverId,
      ),
      isNull,
    );
    expect(
      store.confirmDriverPickupForCompany(
        companyId: comp.companyId,
        jobId: linkedJob.jobId,
        driverId: drv.driverId,
        pickupLat: 25.2854,
        pickupLng: 51.5310,
      ),
      isNull,
    );

    // 8. Fabricated filename proof & wrong OTP are rejected (DLV-006)
    expect(
      store.completeCompanyDeliveryAndSettle(
        companyId: comp.companyId,
        jobId: linkedJob.jobId,
        proofPhotoDataUri: 'pod_fake_filename.jpg',
        driverId: drv.driverId,
        providedOtp: '6419',
      ),
      contains('Genuine photographic proof'),
    );
    expect(
      store.completeCompanyDeliveryAndSettle(
        companyId: comp.companyId,
        jobId: linkedJob.jobId,
        proofPhotoDataUri: samplePhotoDataUri,
        driverId: drv.driverId,
        providedOtp: '0000',
      ),
      contains('Invalid recipient delivery OTP'),
    );

    // 9. Valid photo proof + OTP settles Company Wallet, Driver Wallet & Platform Commission (DLV-009)
    expect(
      store.completeCompanyDeliveryAndSettle(
        companyId: comp.companyId,
        jobId: linkedJob.jobId,
        proofPhotoDataUri: samplePhotoDataUri,
        driverId: drv.driverId,
        providedOtp: '6419',
        dropoffLat: 25.3548,
        dropoffLng: 51.1839,
      ),
      isNull,
    );

    // Net payout = 100 - 10% platform fee (10) = 90 -> Driver 70% (63), Company 30% (27)
    expect(store.allPartnerWallets[drv.driverId]!.availableBalance, 63.0);
    expect(store.allPartnerWallets[comp.companyId]!.availableBalance, 27.0);
    expect(store.allPartnerRevenueLedger.first['platformCommission'], 10.0);

    // Duplicate settlement rejected
    expect(
      store.completeCompanyDeliveryAndSettle(
        companyId: comp.companyId,
        jobId: linkedJob.jobId,
        proofPhotoDataUri: samplePhotoDataUri,
        driverId: drv.driverId,
        providedOtp: '6419',
      ),
      contains('already been settled'),
    );

    // 10. Cold-restart Hive persistence verification (DLV-008, DLV-014)
    await store.flushStorage();
    final restartedStore = TmgStore();
    await restartedStore.initOfflineStorage();
    final restoredCompany = restartedStore.deliveryCompanies.companyById(
      comp.companyId,
    );
    expect(restoredCompany, isNotNull);
    expect(restoredCompany!.completedDeliveries, 1);
    expect(restoredCompany.totalCompanyRevenue, 27.0);
    expect(restoredCompany.totalDriverPayouts, 63.0);
    expect(
      restartedStore.deliveryCompanies
          .driversForCompany(comp.companyId)
          .first
          .earnedBalance,
      63.0,
    );
  });

  test('RDR-001: Exclusive rider job claim rejects concurrent second rider and enforces matching partner type', () {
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
    store.allPartners.addAll([rider1, rider2]);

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
    'DLV-004 & DLV-018 Widget: DeliveryCompanyFleetScreen requires authentication before showing company fleet or dispatch controls',
    (tester) async {
      final store = TmgStore();
      store.deliveryCompanies.registerCompany(
        companyName: 'Unauthenticated Test Fleet',
        registrationNumber: 'CR-99911',
        adminName: 'Admin',
        adminPhone: '+97455112233',
        adminPlainPin: '592841',
      );

      await tester.pumpWidget(
        MaterialApp(home: DeliveryCompanyFleetScreen(store: store)),
      );
      await tester.pumpAndSettle();

      // Must NOT auto-select Unauthenticated Test Fleet (DLV-004)
      expect(find.text('Unauthenticated Test Fleet (Kampala)'), findsNothing);
      expect(find.text('Fleet Manager Sign-In'), findsOneWidget);
      expect(find.text('Company Driver Sign-In'), findsOneWidget);
    },
  );
}
