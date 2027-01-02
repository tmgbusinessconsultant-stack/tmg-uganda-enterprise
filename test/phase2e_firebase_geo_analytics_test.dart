import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/partners/partner_analytics_command_card.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempHiveDir;

  setUpAll(() {
    tempHiveDir = Directory.systemTemp.createTempSync('tmg_partner_phase2e_');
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

  test('Phase 2E: Geo nearest-partner matching, workspace cleanup & Phase 2D guards', () async {
    final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
    final initialBizId = store.activeBusiness.id;

    // 1. Register two delivery riders in Doha at different distances from West Bay (25.3209, 51.5300)
    final nearRider = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_near',
        type: PartnerType.deliveryRider,
        fullName: 'Tariq Express Moto',
        phone: '+97455100001',
        countryCode: 'QA',
        currencyCode: 'QAR',
        accessPin: '1111',
        nationalIdRef: 'QID-29100000001',
        payoutMethod: 'Mobile Money',
        payoutAccount: '+97455100001',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    store.verifyPartnerProfile(nearRider.partnerId, approved: true);
    store.updatePartnerLocation(
      partnerId: nearRider.partnerId,
      lat: 25.3100,
      lng: 51.5250,
    );

    final farRider = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'draft_far',
        type: PartnerType.deliveryRider,
        fullName: 'Al Khor Cargo Van',
        phone: '+97455100002',
        countryCode: 'QA',
        currencyCode: 'QAR',
        accessPin: '2222',
        nationalIdRef: 'QID-29100000002',
        payoutMethod: 'Bank Transfer',
        payoutAccount: 'QA99QNBA0000111222333',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    store.verifyPartnerProfile(farRider.partnerId, approved: true);
    store.updatePartnerLocation(
      partnerId: farRider.partnerId,
      lat: 25.6804,
      lng: 51.4969,
    );

    final geoJob = store.createPartnerJob(
      PartnerJob(
        jobId: 'job_geo_doha_01',
        businessId: initialBizId,
        branchId: 'br_1',
        category: PartnerJobCategory.customerDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'West Bay Same-Hour Delivery',
        pickupLocation: 'West Bay Tower',
        dropoffLocation: 'The Pearl Qatar',
        pickupLat: 25.3209,
        pickupLng: 51.5300,
        dropoffLat: 25.3686,
        dropoffLng: 51.5512,
        rewardAmount: 80.0,
        platformFeePercent: 10.0,
        currencyCode: 'QAR',
        createdAt: DateTime(2026, 12, 5),
      ),
    );

    final nearbyWithin10Km = store.findNearestPartnersForJob(
      geoJob.jobId,
      maxRadiusKm: 10.0,
    );
    expect(nearbyWithin10Km.length, 1);
    expect(nearbyWithin10Km.first.partner.fullName, 'Tariq Express Moto');
    expect(nearbyWithin10Km.first.distanceKm!, lessThan(3.0));

    // 2. Phase 2D edge-case polish checks
    store.verifyPartnerProfile(
      farRider.partnerId,
      approved: false,
      rejectionReason: 'Commercial permit expired',
    );
    final rejectedFar = store.allPartners.firstWhere(
      (p) => p.partnerId == farRider.partnerId,
    );
    expect(rejectedFar.verifiedBy, isNull);
    expect(rejectedFar.verificationReference, isNull);

    // 3. Business deletion cleanup removes business-scoped partner jobs
    store.registerNewClient(
      bossName: 'Temp Cleanup Owner',
      phone: '+97455009988',
      type: BusinessType.values.first,
      planName: 'Starter',
      feeUGX: 50000,
      branchName: 'Temp Branch',
      openTime: '08:00',
      closeTime: '20:00',
      currencyCode: 'QAR',
      bossPin: '4829',
      managerPin: '6193',
    );
    final tempBizId = store.activeBusiness.id;
    store.createPartnerJob(
      PartnerJob(
        jobId: 'job_temp_biz_01',
        businessId: tempBizId,
        branchId: 'br_tmp',
        category: PartnerJobCategory.stockDelivery,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Temp Biz Job',
        pickupLocation: 'A',
        dropoffLocation: 'B',
        rewardAmount: 25.0,
        currencyCode: 'QAR',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    expect(store.allPartnerJobs.any((j) => j.businessId == tempBizId), isTrue);
    expect(store.deleteClientBusiness(tempBizId), isNull);
    expect(store.allPartnerJobs.any((j) => j.businessId == tempBizId), isFalse);

    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  testWidgets(
    'Phase 2E UI: PartnerAnalyticsCommandCard renders marketplace KPIs & leaderboard',
    (tester) async {
      final store = TmgStore();
      final rider = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'draft_ui_rider',
          type: PartnerType.deliveryRider,
          fullName: 'Nadia Courier',
          phone: '+97455778899',
          countryCode: 'QA',
          currencyCode: 'QAR',
          accessPin: '3333',
          nationalIdRef: 'QID-29333444555',
          payoutMethod: 'Mobile Money',
          payoutAccount: '+97455778899',
          createdAt: DateTime(2026, 12, 5),
        ),
      );
      store.verifyPartnerProfile(rider.partnerId, approved: true);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PartnerAnalyticsCommandCard(store: store)),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const Key('partner_analytics_command_card')),
        findsOneWidget,
      );
      expect(find.text('Partner Marketplace Analytics'), findsOneWidget);
      expect(find.text('Nadia Courier (Delivery Rider)'), findsOneWidget);
    },
  );
}
