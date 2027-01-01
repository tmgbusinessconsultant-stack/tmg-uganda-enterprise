import 'package:tmg_app/services/messaging/messaging_attachment_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/message_model.dart';
import 'package:tmg_app/models/partners/partner_job.dart';
import 'package:tmg_app/models/partners/partner_profile.dart';
import 'package:tmg_app/services/messaging/conversation_authorization_service.dart';

BusinessModel _testBiz({String id = 'biz_1', bool isBlocked = false}) {
  return BusinessModel(
    id: id,
    businessName: 'TMG Test Shop',
    businessType: BusinessType.values.first,
    planName: 'Business',
    bossName: 'Alice Owner',
    phone: '+256700000001',
    isBlocked: isBlocked,
    monthlyFeeUGX: 70000,
    amountPaidUGX: 70000,
    branches: [
      BranchModel(
        id: 'br_1',
        name: 'Kampala Main',
        openTime: '08:00',
        closeTime: '20:00',
        workers: [
          WorkerModel(
            id: 'w_cashier',
            name: 'Bob Cashier',
            branchId: 'br_1',
            pin: '1111',
            pinHash: 'h',
            pinSalt: 's',
            pinIterations: 1,
            pinAlgorithm: 'sha256',
            role: 'CASHIER',
          ),
          WorkerModel(
            id: 'w_mgr',
            name: 'Carol Manager',
            branchId: 'br_1',
            pin: '2222',
            pinHash: 'h',
            pinSalt: 's',
            pinIterations: 1,
            pinAlgorithm: 'sha256',
            role: 'MANAGER',
          ),
        ],
      ),
    ],
  );
}

void main() {
  test('1. Cashier resolves as WORKER and cannot impersonate BOSS', () {
    final biz = _testBiz();
    final actor = ConversationAuthorizationService.resolveCurrentActor(
      activeBusiness: biz,
      currentUserRole: 'WORKER',
      activeWorkerId: 'w_cashier',
      loggedInUserName: 'Fake Boss',
      loggedInBranchId: 'br_1',
      overrideAuthUid: 'uid_bob',
    );
    expect(actor, isNotNull);
    expect(actor!.role, 'WORKER');
    expect(actor.displayName, 'Bob Cashier');
    expect(actor.isModerator, isFalse);
  });

  test('2. Revoked/non-existent worker is rejected from messaging', () {
    final biz = _testBiz();
    final actor = ConversationAuthorizationService.resolveCurrentActor(
      activeBusiness: biz,
      currentUserRole: 'WORKER',
      activeWorkerId: 'w_deleted_staff',
      loggedInUserName: 'Ex Staff',
      loggedInBranchId: 'br_1',
    );
    expect(actor, isNull);
  });

  test(
    '3. Worker can delete own message but cannot delete Manager message',
    () {
      final biz = _testBiz();
      final cashier = ConversationAuthorizationService.resolveCurrentActor(
        activeBusiness: biz,
        currentUserRole: 'WORKER',
        activeWorkerId: 'w_cashier',
        loggedInUserName: 'Bob Cashier',
        loggedInBranchId: 'br_1',
      )!;
      final mgr = ConversationAuthorizationService.resolveCurrentActor(
        activeBusiness: biz,
        currentUserRole: 'MANAGER',
        activeWorkerId: 'w_mgr',
        loggedInUserName: 'Carol Manager',
        loggedInBranchId: 'br_1',
      )!;

      final ownMsg = ChatMessageModel(
        id: 'm1',
        businessId: 'biz_1',
        channel: MessageChannel.values.first,
        branchId: 'br_1',
        senderRole: 'WORKER',
        senderName: 'Bob Cashier',
        text: 'Hello',
        sentAt: DateTime.now(),
      );
      final mgrMsg = ChatMessageModel(
        id: 'm2',
        businessId: 'biz_1',
        channel: MessageChannel.values.first,
        branchId: 'br_1',
        senderRole: 'MANAGER',
        senderName: 'Carol Manager',
        text: 'Shift update',
        sentAt: DateTime.now(),
      );

      expect(
        ConversationAuthorizationService.canDeleteMessage(
          actor: cashier,
          message: ownMsg,
        ),
        isTrue,
      );
      expect(
        ConversationAuthorizationService.canDeleteMessage(
          actor: cashier,
          message: mgrMsg,
        ),
        isFalse,
      );
      expect(
        ConversationAuthorizationService.canDeleteMessage(
          actor: mgr,
          message: ownMsg,
        ),
        isTrue,
      );
    },
  );

  test(
    '4. Unassigned partner cannot read or send messages on another partner job',
    () {
      final biz = _testBiz();
      final unassignedPartner = PartnerProfile(
        partnerId: 'part_intruder',
        type: PartnerType.values.first,
        fullName: 'Intruder Rider',
        phone: '+256700000099',
        city: 'Kampala',
        verificationStatus: PartnerVerificationStatus.verified,
        isBlacklisted: false,
        firebaseUid: 'uid_intruder',
        createdAt: DateTime.now(),
      );
      final actor = ConversationAuthorizationService.resolveCurrentActor(
        activeBusiness: biz,
        currentUserRole: 'PARTNER',
        activeWorkerId: null,
        loggedInUserName: 'Intruder Rider',
        loggedInBranchId: null,
        activePartnerSession: unassignedPartner,
        overrideAuthUid: 'uid_intruder',
      );
      final job = PartnerJob(
        jobId: 'job_100',
        businessId: 'biz_1',
        branchId: 'br_1',
        category: PartnerJobCategory.values.first,
        requiredPartnerType: PartnerType.values.first,
        title: 'Deliver order',
        description: 'Urgent',
        pickupLocation: 'Kampala',
        dropoffLocation: 'Entebbe',
        rewardAmount: 15000,
        platformFeePercent: 10,
        currencyCode: 'UGX',
        status: PartnerJobStatus.values.first,
        assignedPartnerId: 'part_assigned_real',
        createdAt: DateTime.now(),
      );
      expect(
        ConversationAuthorizationService.canAccessPartnerJob(
          actor: actor,
          job: job,
        ),
        isFalse,
      );
    },
  );

  test('5. Worker cannot switch to a different tenant workspace where they are not employed', () {
    final otherBiz = BusinessModel(
      id: 'biz_other_company',
      businessName: 'Other Corp',
      businessType: BusinessType.values.first,
      planName: 'Business',
      bossName: 'Other Boss',
      phone: '+256700000088',
      monthlyFeeUGX: 70000,
      amountPaidUGX: 70000,
      branches: [
        BranchModel(
          id: 'br_other',
          name: 'Other Branch',
          openTime: '08:00',
          closeTime: '20:00',
          workers: const [],
        ),
      ],
    );
    final allowed = ConversationAuthorizationService.canSwitchBusiness(
      targetBusiness: otherBiz,
      currentUserRole: 'WORKER',
      activeWorkerId: 'w_cashier',
    );
    expect(allowed, isFalse);
  });

  test(
    '6. Attachment validator rejects oversized files and unsafe extensions',
    () {
      final huge = MessagingAttachmentService.validateAttachment(
        type: ChatAttachmentType.image,
        fileName: 'photo.jpg',
        byteLength: 2 * 1024 * 1024,
      );
      expect(huge.isValid, isFalse);

      final exe = MessagingAttachmentService.validateAttachment(
        type: ChatAttachmentType.file,
        fileName: 'payload.exe',
        byteLength: 1024,
      );
      expect(exe.isValid, isFalse);

      final validPdf = MessagingAttachmentService.validateAttachment(
        type: ChatAttachmentType.file,
        fileName: 'invoice_2026.pdf',
        byteLength: 150 * 1024,
      );
      expect(validPdf.isValid, isTrue);
    },
  );
}
