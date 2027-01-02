import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/partners/partner_withdrawal_request.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempHiveDir;

  setUpAll(() {
    tempHiveDir = Directory.systemTemp.createTempSync('tmg_partner_phase2c_');
    Hive.init(tempHiveDir.path);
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

  test('Phase 2C: Revenue split, Escrow hold/release, Dispute resolution & Withdrawal settlement', () async {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');

    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_ravi',
        type: PartnerType.deliveryRider,
        fullName: 'Ravi Logistics',
        phone: '+97455112233',
        countryCode: 'QA',
        currencyCode: 'QAR',
        accessPin: '4321',
        nationalIdRef: 'QID-29811223344',
        payoutMethod: 'Bank Transfer',
        payoutAccount: 'QA00QNBA0000123456789',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);

    final job = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_escrow_001',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.stockDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Urgent Medical Cold-Chain Transfer',
        pickupLocation: 'Hamad Port Warehouse',
        dropoffLocation: 'Doha Clinic Branch',
        rewardAmount: 100.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    expect(job.platformFeeAmount, 10.0);
    expect(job.partnerPayoutAmount, 90.0);

    expect(
      store.acceptPartnerJob(jobId: job.jobId, partnerId: partner.partnerId),
      isNull,
    );

    expect(
      store.submitPartnerJobForApproval(
        jobId: job.jobId,
        proofPhotoUrl: 'pod_photo_001.jpg',
      ),
      isNull,
    );
    var wallet = store.allPartnerWallets[partner.partnerId]!;
    expect(wallet.pendingPayouts, 90.0);
    expect(wallet.availableBalance, 0.0);
    expect(store.totalPlatformMarketplaceRevenue(currencyCode: 'QAR'), 0.0);

    expect(
      store.approveAndReleasePartnerJobEscrow(
        jobId: job.jobId,
        approvedBy: 'Branch Manager',
      ),
      isNull,
    );
    wallet = store.allPartnerWallets[partner.partnerId]!;
    expect(wallet.pendingPayouts, 0.0);
    expect(wallet.availableBalance, 90.0);
    expect(wallet.lifetimeEarnings, 90.0);
    expect(store.totalPlatformMarketplaceRevenue(currencyCode: 'QAR'), 10.0);
    expect(store.totalPlatformMarketplaceRevenue(currencyCode: 'UGX'), 0.0);

    final overdraftErr = store.requestPartnerWithdrawal(
      partnerId: partner.partnerId,
      amount: 95.0,
    );
    expect(overdraftErr, isNotNull);
    expect(store.allPartnerWallets[partner.partnerId]!.availableBalance, 90.0);

    expect(
      store.requestPartnerWithdrawal(
        partnerId: partner.partnerId,
        amount: 50.0,
      ),
      isNull,
    );
    expect(store.allPartnerWallets[partner.partnerId]!.availableBalance, 40.0);
    final req1 = store.allPartnerWithdrawals.first;
    expect(req1.status, PartnerWithdrawalStatus.pending);

    expect(
      store.approvePartnerWithdrawal(
        requestId: req1.requestId,
        approvedBy: 'Director Amina',
        approverUserId: 'usr_director_amina',
      ),
      isNull,
    );
    expect(
      store.markPartnerWithdrawalPaid(
        requestId: req1.requestId,
        referenceCode: 'QNB-TX-88991',
        paidBy: 'Director Amina',
        providerSettlementConfirmed: true,
      ),
      isNull,
    );
    expect(
      store.allPartnerWithdrawals.first.status,
      PartnerWithdrawalStatus.paid,
    );
    expect(store.allPartnerWithdrawals.first.referenceCode, 'QNB-TX-88991');

    expect(
      store.requestPartnerWithdrawal(
        partnerId: partner.partnerId,
        amount: 20.0,
      ),
      isNull,
    );
    expect(store.allPartnerWallets[partner.partnerId]!.availableBalance, 20.0);
    final req2 = store.allPartnerWithdrawals.first;
    expect(
      store.rejectPartnerWithdrawal(
        requestId: req2.requestId,
        reason: 'Daily limit reached',
      ),
      isNull,
    );
    expect(store.allPartnerWallets[partner.partnerId]!.availableBalance, 40.0);

    final job2 = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_escrow_002',
        businessId: store.activeBusiness.id,
        branchId: 'br_1',
        category: PartnerJobCategory.stockDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Fragile Glassware Transfer',
        pickupLocation: 'Port',
        dropoffLocation: 'Mall',
        rewardAmount: 50.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    expect(
      store.acceptPartnerJob(jobId: job2.jobId, partnerId: partner.partnerId),
      isNull,
    );
    expect(store.submitPartnerJobForApproval(jobId: job2.jobId), isNull);
    expect(store.allPartnerWallets[partner.partnerId]!.pendingPayouts, 45.0);
    expect(
      store.disputePartnerJobEscrow(jobId: job2.jobId, reason: 'Damaged crate'),
      isNull,
    );
    expect(
      store.resolveDisputedPartnerJobEscrow(
        jobId: job2.jobId,
        releaseToPartner: false,
      ),
      isNull,
    );
    expect(store.allPartnerWallets[partner.partnerId]!.pendingPayouts, 0.0);

    await Future.delayed(const Duration(milliseconds: 50));
  });
}
