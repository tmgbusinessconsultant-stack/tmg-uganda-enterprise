import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/partners/partner_location_tracker.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase3b_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'Live GPS telemetry stream updates partner coordinates in real time',
    () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      final partner = store.registerPartnerProfile(
        PartnerProfile(
          partnerId: 'PTR-GPS-01',
          type: PartnerType.deliveryRider,
          fullName: 'Yousef Al-Thani',
          phone: '+97455112233',
          countryCode: 'QA',
          city: 'Doha',
          currencyCode: 'QAR',
          accessPin: '6182',
          createdAt: DateTime.now(),
        ),
      );
      store.verifyPartnerProfile(partner.partnerId, approved: true);
      final controller = StreamController<PartnerGpsPoint>();
      final started = await store.startLivePartnerGps(
        partner.partnerId,
        customStream: controller.stream,
      );
      expect(started, isTrue);
      expect(store.partnerLocationTracker.isTracking, isTrue);
      controller.add(
        PartnerGpsPoint(lat: 25.2854, lng: 51.5310, timestamp: DateTime.now()),
      );
      await Future.delayed(const Duration(milliseconds: 20));
      var updated = store.allPartners.firstWhere(
        (p) => p.partnerId == partner.partnerId,
      );
      expect(updated.lastLat, closeTo(25.2854, 0.0001));
      expect(updated.lastLng, closeTo(51.5310, 0.0001));
      controller.add(
        PartnerGpsPoint(lat: 25.3548, lng: 51.5250, timestamp: DateTime.now()),
      );
      await Future.delayed(const Duration(milliseconds: 20));
      updated = store.allPartners.firstWhere(
        (p) => p.partnerId == partner.partnerId,
      );
      expect(updated.lastLat, closeTo(25.3548, 0.0001));
      await store.stopLivePartnerGps();
      await controller.close();
      expect(store.partnerLocationTracker.isTracking, isFalse);
    },
  );

  test('Real-time notifications fire on job post & partner accept, and support mark-all-read', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'PTR-NTF-01',
        type: PartnerType.deliveryRider,
        fullName: 'Amira Hassan',
        phone: '+97455998877',
        countryCode: 'QA',
        city: 'Doha',
        currencyCode: 'QAR',
        accessPin: '3579',
        createdAt: DateTime.now(),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);
    final job = store.createPartnerJob(
      PartnerJob(
        jobId: 'JOB-NTF-01',
        businessId: store.activeBusinessId,
        branchId: 'BR-01',
        category: PartnerJobCategory.values.first,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'Al Sadd Urgent Courier',
        pickupLocation: 'Al Sadd',
        dropoffLocation: 'The Pearl',
        rewardAmount: 65,
        currencyCode: 'QAR',
        createdAt: DateTime.now(),
      ),
    );
    final partnerNotifs = store.notificationsForPartner(partner.partnerId);
    expect(
      partnerNotifs.any(
        (n) => n.type == 'JOB_POSTED' && n.jobId == job.jobId && !n.isRead,
      ),
      isTrue,
    );
    expect(
      store.acceptPartnerJob(jobId: job.jobId, partnerId: partner.partnerId),
      isNull,
    );
    final bizNotifs = store.notificationsForBusiness(store.activeBusinessId);
    expect(
      bizNotifs.any(
        (n) => n.type == 'JOB_ACCEPTED' && n.jobId == job.jobId && !n.isRead,
      ),
      isTrue,
    );
    store.markAllPartnerNotificationsRead(
      recipientId: partner.partnerId,
      recipientRole: 'PARTNER',
    );
    expect(
      store.notificationsForPartner(partner.partnerId).every((n) => n.isRead),
      isTrue,
    );
  });
}
