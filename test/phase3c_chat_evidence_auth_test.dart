import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/models/partners/partner_dispute.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase3c_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Per-job chat sends messages with attachments & emits counterparty notifications', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'PTR-CHAT-01',
        type: PartnerType.deliveryRider,
        fullName: 'Khalid Al-Naimi',
        phone: '+97455223344',
        countryCode: 'QA',
        city: 'Doha',
        currencyCode: 'QAR',
        accessPin: '2468',
        createdAt: DateTime.now(),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);
    final job = store.createPartnerJob(
      PartnerJob(
        jobId: 'JOB-CHAT-01',
        businessId: store.activeBusinessId,
        branchId: 'BR-01',
        category: PartnerJobCategory.values.first,
        requiredPartnerType: PartnerType.deliveryRider,
        title: 'VIP Pharmacy Delivery',
        pickupLocation: 'Musheireb',
        dropoffLocation: 'West Bay',
        rewardAmount: 55,
        currencyCode: 'QAR',
        createdAt: DateTime.now(),
      ),
    );
    // Chat blocked before partner assignment
    expect(
      store.sendPartnerJobMessage(
        jobId: job.jobId,
        senderRole: 'BUSINESS',
        senderName: 'Store Manager',
        body: 'Hello?',
      ),
      isNotNull,
    );
    expect(
      store.acceptPartnerJob(jobId: job.jobId, partnerId: partner.partnerId),
      isNull,
    );
    expect(
      store.sendPartnerJobMessage(
        jobId: job.jobId,
        senderRole: 'BUSINESS',
        senderName: 'Store Manager',
        body: 'Please call reception at Gate 2.',
      ),
      isNull,
    );
    expect(
      store.loginAsPartner(phoneOrId: partner.phone, plainPin: '2468'),
      isNull,
    ); // switch actor to PARTNER
    expect(
      store.sendPartnerJobMessage(
        jobId: job.jobId,
        senderRole: 'PARTNER',
        senderName: partner.fullName,
        body: 'Arrived at Gate 2, uploading gate pass.',
        attachmentUrl: 'googleapis.com',
      ),
      isNull,
    );
    final thread = store.messagesForPartnerJob(job.jobId);
    expect(thread.length, 2);
    expect(thread.last.attachmentUrl, 'googleapis.com');
    expect(
      store
          .notificationsForPartner(partner.partnerId)
          .any((n) => n.type == 'CHAT_MESSAGE'),
      isTrue,
    );
    expect(
      store
          .notificationsForBusiness(store.activeBusinessId)
          .any((n) => n.type == 'CHAT_MESSAGE'),
      isTrue,
    );
  });

  test('Dispute evidence attachments & Firebase Auth UID partner session binding work end-to-end', () {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    final partner = store.registerPartnerProfile(
      PartnerProfile(
        partnerId: 'PTR-AUTH-01',
        type: PartnerType.deliveryRider,
        fullName: 'Nadia Mansour',
        phone: '+97455334455',
        countryCode: 'QA',
        city: 'Doha',
        currencyCode: 'QAR',
        accessPin: '9753',
        createdAt: DateTime.now(),
      ),
    );
    store.verifyPartnerProfile(partner.partnerId, approved: true);
    // Authenticate partner ownership first, then bind Firebase Auth UID
    expect(
      store.loginAsPartner(phoneOrId: partner.phone, plainPin: '9753'),
      isNull,
    );
    expect(
      store.bindPartnerFirebaseUid(
        partnerId: partner.partnerId,
        firebaseUid: 'fb_uid_nadia_99',
      ),
      isNull,
    );
    expect(store.loginPartnerWithFirebaseUid('fb_uid_nadia_99'), isNull);
    expect(store.activePartnerSession?.partnerId, partner.partnerId);
    // Open dispute & attach photo evidence
    store.allPartnerDisputes.add(
      PartnerDispute(
        disputeId: 'DSP-EVID-01',
        jobId: 'JOB-999',
        partnerId: partner.partnerId,
        businessId: store.activeBusinessId,
        description: 'Customer claimed box seal was opened',
        createdAt: DateTime.now(),
      ),
    );
    expect(
      store.attachPartnerDisputeEvidence(
        disputeId: 'DSP-EVID-01',
        evidenceUrl: 'googleapis.com',
        uploadedBy: partner.fullName,
      ),
      isNull,
    );
    final updatedDispute = store.allPartnerDisputes.firstWhere(
      (d) => d.disputeId == 'DSP-EVID-01',
    );
    expect(updatedDispute.evidenceUrls, ['googleapis.com']);
    // Verify firestore.rules covers marketplace_partner_messages
    final rules = File('firestore.rules').readAsStringSync();
    expect(rules.contains('match /marketplace_partner_messages/'), isTrue);
  });
}
