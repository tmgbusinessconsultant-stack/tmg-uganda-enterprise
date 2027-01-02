import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase3a_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Automatic ISO-week and monthly job counter rollover resets cleanly across periods', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');

    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'PTR-ROLL-01',
        type: PartnerType.deliveryRider,
        fullName: 'Hassan Al-Kuwari',
        phone: '+97455001122',
        countryCode: 'QA',
        city: 'Doha',
        currencyCode: 'QAR',
        accessPin: '4921',
        createdAt: DateTime(2026, 12, 1),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);

    // Seed accumulated counters from 2026-W49 / 2026-12
    final idx = store.allPartners.indexWhere(
      (p) => p.partnerId == partner.partnerId,
    );
    store.allPartners[idx] = store.allPartners[idx].copyWith(
      weeklyJobs: 9,
      monthlyJobs: 34,
      weeklyPeriodKey: '2026-W49',
      monthlyPeriodKey: '2026-12',
    );

    // Next week in same month (Monday Dec 7, 2026 -> 2026-W50, 2026-12)
    final weekResetCount = store.rolloverPartnerJobCounters(
      asOf: DateTime(2026, 12, 7, 8, 0),
    );
    expect(weekResetCount, 1);
    var updated = store.allPartners.firstWhere(
      (p) => p.partnerId == partner.partnerId,
    );
    expect(updated.weeklyJobs, 0);
    expect(updated.monthlyJobs, 34);
    expect(updated.weeklyPeriodKey, '2026-W50');

    // New year / new month (Friday Jan 1, 2027 -> 2026-W53, 2027-01)
    store.rolloverPartnerJobCounters(asOf: DateTime(2027, 1, 1, 8, 0));
    updated = store.allPartners.firstWhere(
      (p) => p.partnerId == partner.partnerId,
    );
    expect(updated.weeklyJobs, 0);
    expect(updated.monthlyJobs, 0);
    expect(updated.monthlyPeriodKey, '2027-01');
  });

  test('Real-time snapshot delta merge preserves local paid job against stale cloud status', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');

    final localPaidJob = PartnerJob(
      jobId: 'JOB-SYNC-01',
      businessId: store.activeBusinessId,
      branchId: 'BR-MAIN',
      category: PartnerJobCategory.values.first,
      requiredPartnerType: PartnerType.deliveryRider,
      title: 'Lusail Express Drop',
      pickupLocation: 'West Bay',
      dropoffLocation: 'Lusail Marina',
      rewardAmount: 85,
      platformFeePercent: 10,
      currencyCode: 'QAR',
      status: PartnerJobStatus.paid,
      assignedPartnerId: 'PTR-01',
      createdAt: DateTime(2026, 12, 5, 9, 0),
      completedAt: DateTime(2026, 12, 5, 10, 15),
    );
    store.allPartnerJobs.add(localPaidJob);

    // Simulate stale cloud delta arriving with status = inTransit
    final staleCloudJob = localPaidJob.copyWith(
      status: PartnerJobStatus.inTransit,
      completedAt: null,
    );
    store.applyPartnerEcosystemSnapshot({
      'jobs': [staleCloudJob],
    }, persist: false);

    final merged = store.allPartnerJobs.firstWhere(
      (j) => j.jobId == 'JOB-SYNC-01',
    );
    expect(merged.status, PartnerJobStatus.paid);
    expect(merged.completedAt, isNotNull);
  });

  test('firestore.rules enforces Zero-Trust rules for all 7 Partner Marketplace collections', () {
    final rules = File('firestore.rules').readAsStringSync();
    for (final col in [
      'marketplace_partners',
      'marketplace_partner_jobs',
      'marketplace_partner_wallets',
      'marketplace_partner_withdrawals',
      'marketplace_partner_reviews',
      'marketplace_partner_disputes',
      'marketplace_partner_revenue',
    ]) {
      expect(
        rules.contains('match /$col/'),
        isTrue,
        reason: 'Missing rule for $col',
      );
    }
  });
}
