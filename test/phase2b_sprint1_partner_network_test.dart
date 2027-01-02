import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/partners/partner_onboarding_sheet.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/models/partners/partner_wallet.dart';
import 'package:tmg_app/services/partners/partner_trust_service.dart';

void main() {
  group('Phase 2B Sprint 1: TMG Partner Network & Job-Seeker Onboarding', () {
    test('1. Trust Score Engine computes 0-100 score accurately with verification & disputes', () {
      final unverified = PartnerProfile(
        partnerId: 'ptn_1',
        type: PartnerType.deliveryRider,
        fullName: 'Ashok Rider',
        phone: '+97455001122',
        verificationStatus: PartnerVerificationStatus.pendingVerification,
        completedJobs: 10,
        totalAssignedJobs: 10,
        successfulDeliveries: 10,
        averageRating: 5.0,
        createdAt: DateTime(2026, 12, 5),
      );
      final scoreUnverified = PartnerTrustService.calculateTrustScore(
        unverified,
        responseSpeedScore: 1.0,
      );
      expect(scoreUnverified, 79.0);
      final verified = unverified.copyWith(
        verificationStatus: PartnerVerificationStatus.verified,
        successfulDeliveries: 25,
      );
      final scoreVerified = PartnerTrustService.calculateTrustScore(
        verified,
        responseSpeedScore: 1.0,
      );
      expect(scoreVerified, 100.0);
      final disputed = verified.copyWith(disputesCount: 1);
      expect(
        PartnerTrustService.calculateTrustScore(
          disputed,
          responseSpeedScore: 1.0,
        ),
        85.0,
      );
    });

    test('2. PartnerWallet credits job payouts and serializes cleanly', () {
      const wallet = PartnerWallet(partnerId: 'ptn_suraj', currencyCode: 'QAR');
      final updated = wallet.creditJobPayout(
        jobId: 'job_westbay_01',
        sourceCategory: 'Delivery',
        amount: 60.0,
      );
      expect(updated.availableBalance, 60.0);
      expect(updated.lifetimeEarnings, 60.0);
      expect(updated.transactions.length, 1);
      final restored = PartnerWallet.fromJson(updated.toJson());
      expect(restored.availableBalance, 60.0);
      expect(restored.transactions.first.jobId, 'job_westbay_01');
    });

    test(
      '3. PartnerJob tracks 5-point delivery proof and serializes cleanly',
      () {
        final job = PartnerJob(
          jobId: 'job_101',
          businessId: 'biz_doha',
          branchId: 'br_westbay',
          category: PartnerJobCategory.stockDelivery,
          requiredPartnerType: PartnerType.deliveryRider,
          title: 'Deliver 20 crates of water to West Bay Branch',
          pickupLocation: 'Industrial Area Warehouse',
          dropoffLocation: 'West Bay Branch',
          rewardAmount: 60.0,
          currencyCode: 'QAR',
          deliveryOtp: '4829',
          proofPhotoUrl: 'example.com',
          arrivalLat: 25.321,
          arrivalLng: 51.531,
          createdAt: DateTime(2026, 12, 5),
        );
        expect(job.hasDeliveryProof, isTrue);
        final roundTrip = PartnerJob.fromJson(job.toJson());
        expect(roundTrip.title, job.title);
        expect(roundTrip.rewardAmount, 60.0);
        expect(roundTrip.deliveryOtp, '4829');
      },
    );

    testWidgets(
      '4. 4-Step PartnerOnboardingSheet submits PENDING_VERIFICATION profile',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        PartnerProfile? created;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PartnerOnboardingSheet(onSubmitted: (p) => created = p),
            ),
          ),
        );
        await tester.tap(find.text('Supplier'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).at(0),
          'Suraj Custom Supply',
        );
        await tester.enterText(find.byType(TextField).at(1), '+97455123456');
        await tester.enterText(find.byType(TextField).at(4), '2468');
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(0), 'QID-29012345678');
        await tester.enterText(
          find.byType(TextField).at(2),
          'Doha Corniche Villa 12',
        );
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).at(0),
          'QA58DOHB00001234567890',
        );
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Submit Partner Application'));
        await tester.pumpAndSettle();
        expect(created, isNotNull);
        expect(created!.fullName, 'Suraj Custom Supply');
        expect(created!.type, PartnerType.supplier);
        expect(
          created!.verificationStatus,
          PartnerVerificationStatus.pendingVerification,
        );
        expect(created!.payoutAccount, 'QA58DOHB00001234567890');
      },
    );
  });
}
