import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempHiveDir;

  setUpAll(() {
    tempHiveDir = Directory.systemTemp.createTempSync('tmg_partner_phase2e5_');
    try {
      Hive.init(tempHiveDir.path);
    } catch (_) {}
  });

  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (_) {}
    try {
      if (tempHiveDir.existsSync()) {
        tempHiveDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  test('Phase 2E.5: Availability shifts, Workload balancing, Compliance expiry, Reinstatement & Contracts', () async {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    final now = DateTime(2026, 12, 5, 14, 0);
    final riderA = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_a',
        type: PartnerType.deliveryRider,
        fullName: 'Rider Alpha',
        phone: '+97455200001',
        countryCode: 'QA',
        currencyCode: 'QAR',
        accessPin: '1111',
        nationalIdRef: 'QID-29200000001',
        payoutMethod: 'Mobile Money',
        payoutAccount: '+97455200001',
        createdAt: now,
      ),
    );
    store.verifyPartnerProfile(riderA.partnerId, approved: true);
    store.updatePartnerLocation(
      partnerId: riderA.partnerId,
      lat: 25.3209,
      lng: 51.5300,
    );
    final riderB = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_b',
        type: PartnerType.deliveryRider,
        fullName: 'Rider Beta',
        phone: '+97455200002',
        countryCode: 'QA',
        currencyCode: 'QAR',
        accessPin: '2222',
        nationalIdRef: 'QID-29200000002',
        payoutMethod: 'Mobile Money',
        payoutAccount: '+97455200002',
        createdAt: now,
      ),
    );
    store.verifyPartnerProfile(riderB.partnerId, approved: true);
    store.updatePartnerLocation(
      partnerId: riderB.partnerId,
      lat: 25.3209,
      lng: 51.5300,
    );
    store.updatePartnerAvailability(
      partnerId: riderB.partnerId,
      isOnline: true,
      isAcceptingJobs: true,
      availableFrom: '18:00',
      availableUntil: '23:00',
      maxDailyJobs: 2,
    );
    final job1 = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_2e5_01',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.customerDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Afternoon Express Order #1',
        pickupLocation: 'West Bay',
        dropoffLocation: 'Lusail',
        pickupLat: 25.3209,
        pickupLng: 51.5300,
        rewardAmount: 50.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: now,
      ),
    );
    expect(
      store.acceptPartnerJob(
        jobId: job1.jobId,
        partnerId: riderB.partnerId,
        asOf: now,
      ),
      isNotNull,
    );
    expect(
      store.acceptPartnerJob(
        jobId: job1.jobId,
        partnerId: riderA.partnerId,
        asOf: now,
      ),
      isNull,
    );
    var pA = store.allPartners.firstWhere(
      (p) => p.partnerId == riderA.partnerId,
    );
    expect(pA.activeJobs, 1);
    expect(pA.weeklyJobs, 1);
    expect(pA.monthlyJobs, 1);
    final evening = DateTime(2026, 12, 5, 19, 0);
    final job2 = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_2e5_02',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.customerDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Evening Express Order #2',
        pickupLocation: 'West Bay',
        dropoffLocation: 'Al Sadd',
        pickupLat: 25.3209,
        pickupLng: 51.5300,
        rewardAmount: 55.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: evening,
      ),
    );
    final ranked = store.findNearestPartnersForJob(job2.jobId);
    expect(ranked.length, greaterThanOrEqualTo(1));
    expect(
      store.submitPartnerJobForApproval(
        jobId: job1.jobId,
        proofPhotoUrl: 'pod_1.jpg',
      ),
      isNull,
    );
    expect(store.approveAndReleasePartnerJobEscrow(jobId: job1.jobId), isNull);
    pA = store.allPartners.firstWhere((p) => p.partnerId == riderA.partnerId);
    expect(pA.activeJobs, 0);
    expect(pA.weeklyJobs, 1);
    store.updatePartnerComplianceDocuments(
      partnerId: riderA.partnerId,
      kycExpiryDate: now.add(const Duration(days: 15)),
    );
    pA = store.allPartners.firstWhere((p) => p.partnerId == riderA.partnerId);
    expect(pA.complianceStatusAt(now), PartnerComplianceStatus.expiringSoon);
    store.updatePartnerComplianceDocuments(
      partnerId: riderB.partnerId,
      licenseExpiryDate: now.subtract(const Duration(days: 1)),
    );
    final evalResult = store.evaluatePartnerComplianceExpiries(asOf: now);
    expect(evalResult['suspendedCount'], 1);
    expect(
      (evalResult['expiringSoonPartnerIds'] as List),
      contains(riderA.partnerId),
    );
    var pB = store.allPartners.firstWhere(
      (p) => p.partnerId == riderB.partnerId,
    );
    expect(pB.verificationStatus, PartnerVerificationStatus.suspended);
    expect(
      store.reinstatePartnerProfile(
        partnerId: riderB.partnerId,
        reinstatedBy: 'Compliance Officer',
        notes: 'Renewed Ministry of Transport permit verified',
        extendedLicenseExpiryDate: now.add(const Duration(days: 365)),
      ),
      isNull,
    );
    pB = store.allPartners.firstWhere((p) => p.partnerId == riderB.partnerId);
    expect(pB.isVerified, isTrue);
    expect(pB.suspensionReason, isNull);
    expect(pB.complianceStatusAt(now), PartnerComplianceStatus.valid);
    expect(
      store.recordPartnerContractAcceptance(
        partnerId: riderA.partnerId,
        contractVersion: 'TMG-SLA-v2.5',
        signedAt: now,
        expiresAt: now.add(const Duration(days: 365)),
      ),
      isNull,
    );
    pA = store.allPartners.firstWhere((p) => p.partnerId == riderA.partnerId);
    expect(pA.contractStatus, PartnerContractStatus.active);
    expect(pA.contractVersion, 'TMG-SLA-v2.5');
    expect(pA.isContractBlockedAt(now), isFalse);
    expect(
      store.blacklistPartnerProfile(
        partnerId: riderB.partnerId,
        reason: 'Repeated fraud policy violation',
      ),
      isNull,
    );
    expect(
      store.reinstatePartnerProfile(partnerId: riderB.partnerId),
      isNotNull,
    );
    expect(
      store.acceptPartnerJob(
        jobId: job2.jobId,
        partnerId: riderB.partnerId,
        asOf: evening,
      ),
      isNotNull,
    );
    await Future.delayed(const Duration(milliseconds: 50));
  });
  test('Dispute cancellation decrements activeJobs & restores capacity; suspend/reject clear stale metadata', () async {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_grace',
        type: PartnerType.deliveryRider,
        fullName: 'Grace Namukasa',
        phone: '+256700444555',
        countryCode: 'UG',
        city: 'Kampala',
        currencyCode: 'UGX',
        accessPin: '7391',
        vehicleType: 'Motorbike',
        payoutMethod: 'MTN MoMo',
        payoutAccount: '+256700444555',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    store.verifyPartnerProfile(
      partner.partnerId,
      approved: true,
      verifiedBy: 'Admin A',
    );
    store.updatePartnerAvailability(
      partnerId: partner.partnerId,
      isOnline: true,
      isAcceptingJobs: true,
      maxDailyJobs: 1,
    );
    final job = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_p0_dispute_cancel',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.customerDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Airport Parcel Run',
        pickupLocation: 'Nakasero',
        dropoffLocation: 'Entebbe',
        rewardAmount: 25000.0,
        platformFeePercent: 10.0,
        currencyCode: 'UGX',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    expect(
      store.acceptPartnerJob(jobId: job.jobId, partnerId: partner.partnerId),
      isNull,
    );
    var p = store.allPartners.firstWhere(
      (x) => x.partnerId == partner.partnerId,
    );
    expect(p.activeJobs, 1);
    expect(p.availability.hasCapacity, isFalse);
    expect(
      store.submitPartnerJobForApproval(
        jobId: job.jobId,
        proofPhotoUrl: 'pod.jpg',
      ),
      isNull,
    );
    expect(
      store.disputePartnerJobEscrow(
        jobId: job.jobId,
        reason: 'Package not picked up',
      ),
      isNull,
    );
    expect(
      store.resolveDisputedPartnerJobEscrow(
        jobId: job.jobId,
        releaseToPartner: false,
        resolvedBy: 'TMG Admin',
      ),
      isNull,
    );
    p = store.allPartners.firstWhere((x) => x.partnerId == partner.partnerId);
    expect(p.activeJobs, 0);
    expect(p.availability.currentActiveJobs, 0);
    expect(p.availability.hasCapacity, isTrue);
    store.verifyPartnerProfile(
      partner.partnerId,
      approved: false,
      verifiedBy: 'Rejector Admin',
      rejectionReason: 'Blurry ID',
    );
    p = store.allPartners.firstWhere((x) => x.partnerId == partner.partnerId);
    expect(p.verifiedBy, isNull);
    expect(p.rejectionReason, 'Blurry ID');
    store.suspendPartnerProfile(
      partner.partnerId,
      suspensionReason: 'Audit hold',
      suspendedBy: 'Compliance Officer',
    );
    p = store.allPartners.firstWhere((x) => x.partnerId == partner.partnerId);
    expect(p.verifiedBy, isNull);
    expect(p.verificationReference, isNull);
    expect(p.rejectionReason, isNull);
    expect(p.suspensionReason, 'Audit hold');
    expect(p.availability.isOnline, isFalse);
  });

  test('findNearestPartnersForJob(asOf:) matches acceptPartnerJob shift window & Partner PIN login works', () async {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_tariq',
        type: PartnerType.deliveryRider,
        fullName: 'Tariq Al-Mansoori',
        phone: '+97455512345',
        countryCode: 'QA',
        city: 'Doha',
        currencyCode: 'QAR',
        accessPin: '8426',
        vehicleType: 'Van',
        payoutMethod: 'Bank Transfer',
        payoutAccount: 'QA00123456789',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);
    store.updatePartnerAvailability(
      partnerId: partner.partnerId,
      isOnline: true,
      isAcceptingJobs: true,
      availableFrom: '09:00',
      availableUntil: '17:00',
    );
    store.updatePartnerLocation(
      partnerId: partner.partnerId,
      lat: 25.3209,
      lng: 51.5300,
    );
    final job = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_p0_asof',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.customerDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Evening Bulk Drop',
        pickupLocation: 'West Bay',
        dropoffLocation: 'Lusail',
        pickupLat: 25.3209,
        pickupLng: 51.5300,
        rewardAmount: 120.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    final afterHours = DateTime(2026, 12, 5, 20, 30);
    final inShift = DateTime(2026, 12, 5, 11, 30);
    expect(
      store.findNearestPartnersForJob(job.jobId, asOf: afterHours),
      isEmpty,
    );
    expect(store.findNearestPartnersForJob(job.jobId, asOf: inShift).length, 1);
    final loginErr = store.loginAsPartner(
      phoneOrId: partner.phone,
      plainPin: '8426',
    );
    expect(loginErr, isNull);
    expect(store.activePartnerSession?.partnerId, partner.partnerId);
  });
}
