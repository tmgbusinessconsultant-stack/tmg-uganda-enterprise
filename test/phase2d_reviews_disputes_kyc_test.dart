import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tmg_app/models/partners/partner_dispute.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempHiveDir;

  setUpAll(() {
    tempHiveDir = Directory.systemTemp.createTempSync('tmg_partner_phase2d_');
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

  test('Phase 2D: PartnerReview ratings, structured PartnerDispute cases & KYC lifecycle metadata', () async {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');

    // 1. Register & approve KYC with structured verification metadata
    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_amina',
        type: PartnerType.serviceProvider,
        fullName: 'Amina Electrical & HVAC',
        phone: '+97455889900',
        countryCode: 'QA',
        currencyCode: 'QAR',
        accessPin: '7890',
        nationalIdRef: 'QID-29099887766',
        payoutMethod: 'Bank Transfer',
        payoutAccount: 'QA11QISB0000998877665',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    store.verifyPartnerProfile(
      partner.partnerId,
      approved: true,
      verifiedBy: 'Compliance Lead',
      verificationReference: 'TMG-KYC-2026-0091',
    );

    final verified = store.allPartners.firstWhere(
      (p) => p.partnerId == partner.partnerId,
    );
    expect(verified.isVerified, isTrue);
    expect(verified.verifiedBy, 'Compliance Lead');
    expect(verified.verificationReference, 'TMG-KYC-2026-0091');
    expect(verified.verifiedAt, isNotNull);

    // 2. Complete & release escrow for Job 1, then submit a 4.0-star review
    final job1 = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_p2d_01',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.fieldService,
        requiredPartnerType: PartnerType.serviceProvider,
        title: 'Cold Room Compressor Calibration',
        pickupLocation: 'West Bay Branch',
        dropoffLocation: 'West Bay Branch',
        rewardAmount: 200.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    // Disputing an OPEN job without held escrow must be rejected
    expect(
      store.disputePartnerJobEscrow(
        jobId: job1.jobId,
        reason: 'Invalid early dispute',
      ),
      isNotNull,
    );

    expect(
      store.acceptPartnerJob(jobId: job1.jobId, partnerId: verified.partnerId),
      isNull,
    );
    expect(
      store.submitPartnerJobForApproval(
        jobId: job1.jobId,
        proofPhotoUrl: 'hvac_report.jpg',
      ),
      isNull,
    );
    expect(store.approveAndReleasePartnerJobEscrow(jobId: job1.jobId), isNull);

    expect(
      store.submitPartnerReview(
        jobId: job1.jobId,
        rating: 4.0,
        comment: 'Arrived on time and calibrated gauges accurately.',
        reviewedBy: 'Store Manager',
      ),
      isNull,
    );
    // Duplicate review on same job must be blocked
    expect(
      store.submitPartnerReview(jobId: job1.jobId, rating: 5.0),
      isNotNull,
    );

    final afterReview = store.allPartners.firstWhere(
      (p) => p.partnerId == verified.partnerId,
    );
    expect(afterReview.averageRating, 4.0);
    expect(store.reviewsForPartner(verified.partnerId).length, 1);

    // 3. Open structured PartnerDispute on Job 2 and resolve in partner favor
    final job2 = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_p2d_02',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.fieldService,
        requiredPartnerType: PartnerType.serviceProvider,
        title: 'Backup Generator Load Test',
        pickupLocation: 'Lusail Hub',
        dropoffLocation: 'Lusail Hub',
        rewardAmount: 150.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    expect(
      store.acceptPartnerJob(jobId: job2.jobId, partnerId: verified.partnerId),
      isNull,
    );
    expect(
      store.submitPartnerJobForApproval(
        jobId: job2.jobId,
        proofPhotoUrl: 'gen_test.jpg',
      ),
      isNull,
    );

    expect(
      store.disputePartnerJobEscrow(
        jobId: job2.jobId,
        category: PartnerDisputeCategory.lateDelivery,
        reason: 'Technician arrived 35 minutes past scheduled window.',
        evidenceUrls: const ['gate_log_photo.png'],
      ),
      isNull,
    );
    expect(store.openDisputesForBusiness(store.activeBusiness.id).length, 1);
    final openCase = store
        .openDisputesForBusiness(store.activeBusiness.id)
        .first;
    expect(openCase.category, PartnerDisputeCategory.lateDelivery);
    expect(openCase.evidenceUrls, ['gate_log_photo.png']);
    expect(
      store.resolveDisputedPartnerJobEscrow(
        jobId: job2.jobId,
        releaseToPartner: true,
        resolvedBy: 'Operations Director',
        resolutionNotes: 'Traffic delay verified; work completed to spec.',
      ),
      isNull,
    );
    expect(store.openDisputesForBusiness(store.activeBusiness.id), isEmpty);
    final closedCase = store.allPartnerDisputes.firstWhere(
      (d) => d.disputeId == openCase.disputeId,
    );
    expect(closedCase.status, PartnerDisputeStatus.resolvedPartnerFavored);
    expect(
      closedCase.resolutionNotes,
      'Traffic delay verified; work completed to spec.',
    );
    expect(closedCase.resolvedAt, isNotNull);
    // 4. Suspend partner with compliance reason & clear verifiedAt
    store.suspendPartnerProfile(
      verified.partnerId,
      suspensionReason: 'Annual electrical license renewal required',
      suspendedBy: 'Compliance Lead',
    );
    final suspended = store.allPartners.firstWhere(
      (p) => p.partnerId == verified.partnerId,
    );
    expect(suspended.verificationStatus, PartnerVerificationStatus.suspended);
    expect(
      suspended.suspensionReason,
      'Annual electrical license renewal required',
    );
    expect(suspended.verifiedAt, isNull);
    // 5. Rejecting a partner clears stale verificationReference & verifiedAt
    store.verifyPartnerProfile(
      verified.partnerId,
      approved: false,
      rejectionReason: 'Expired trade license',
    );
    final rejected = store.allPartners.firstWhere(
      (p) => p.partnerId == verified.partnerId,
    );
    expect(rejected.verificationStatus, PartnerVerificationStatus.rejected);
    expect(rejected.verificationReference, isNull);
    expect(rejected.verifiedAt, isNull);
    expect(rejected.rejectionReason, 'Expired trade license');
    await Future.delayed(const Duration(milliseconds: 50));
  });
}
