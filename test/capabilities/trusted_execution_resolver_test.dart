import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/capabilities/trusted_execution_policy.dart';
import 'package:tmg_app/core/capabilities/trusted_execution_resolver.dart';

void main() {
  tearDown(() {
    TrustedExecutionResolver.claimsResolverOverride = null;
  });

  group('Stage 11A-6D6 & 11A-7A: TrustedExecutionResolver UID, Scope & Permission Binding', () {
    test('1. Missing Firebase session is denied', () async {
      TrustedExecutionResolver.claimsResolverOverride = ({
        String? expectedBusinessId,
      }) async => null;

      final res = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentCreate,
        expectedActorUid: 'uid_amina',
        businessId: 'biz_doha_01',
        branchId: 'MAIN',
      );
      expect(res.allowed, isFalse);
      expect(res.decision, TrustedExecutionDecision.denied);
    });

    test('2. Missing actor UID, tenant ID, or branch ID is denied', () async {
      final noUid = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentCreate,
        expectedActorUid: '',
        businessId: 'biz_doha_01',
        branchId: 'MAIN',
      );
      expect(noUid.allowed, isFalse);

      final noBiz = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentCreate,
        expectedActorUid: 'uid_amina',
        businessId: '   ',
        branchId: 'MAIN',
      );
      expect(noBiz.allowed, isFalse);

      final noBranch = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentCreate,
        expectedActorUid: 'uid_amina',
        businessId: 'biz_doha_01',
        branchId: '',
      );
      expect(noBranch.allowed, isFalse);
    });

    test(
      '3. Actor UID mismatch is denied even with valid tenant & permissions',
      () async {
        TrustedExecutionResolver.claimsResolverOverride =
            ({String? expectedBusinessId}) async => {
              'uid': 'uid_real_session',
              'businessId': 'biz_doha_01',
              'branchId': 'ALL',
              'permissions': ['documents.write'],
            };

        final res = await TrustedExecutionResolver.authorize(
          action: TrustedExecutionAction.documentCreate,
          expectedActorUid: 'uid_spoofed_actor',
          businessId: 'biz_doha_01',
          branchId: 'MAIN',
        );
        expect(res.allowed, isFalse);
        expect(res.reason, contains('UID'));
      },
    );

    test('4. Missing or malformed permission claims are denied', () async {
      TrustedExecutionResolver.claimsResolverOverride =
          ({String? expectedBusinessId}) async => {
            'uid': 'uid_amina',
            'businessId': 'biz_doha_01',
            'branchId': 'MAIN',
            'role': 'BOSS',
          };

      final res = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentApprove,
        expectedActorUid: 'uid_amina',
        businessId: 'biz_doha_01',
        branchId: 'MAIN',
      );
      expect(res.allowed, isFalse);
    });

    test('5. Cross-tenant claims are denied', () async {
      TrustedExecutionResolver.claimsResolverOverride =
          ({String? expectedBusinessId}) async => {
            'uid': 'uid_amina',
            'businessId': 'biz_other_tenant',
            'branchId': 'ALL',
            'permissions': ['documents.write'],
          };

      final res = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentCreate,
        expectedActorUid: 'uid_amina',
        businessId: 'biz_doha_01',
        branchId: 'MAIN',
      );
      expect(res.allowed, isFalse);
    });

    test('6. Branch mismatch is denied', () async {
      TrustedExecutionResolver.claimsResolverOverride =
          ({String? expectedBusinessId}) async => {
            'uid': 'uid_staff',
            'businessId': 'biz_doha_01',
            'branchId': 'BRANCH_WEST_BAY',
            'permissions': ['documents.write'],
          };

      final res = await TrustedExecutionResolver.authorize(
        action: TrustedExecutionAction.documentCreate,
        expectedActorUid: 'uid_staff',
        businessId: 'biz_doha_01',
        branchId: 'BRANCH_LUSAIL',
      );
      expect(res.allowed, isFalse);
    });

    test(
      '7. Missing authoritative action permission is denied even for BOSS role',
      () async {
        TrustedExecutionResolver.claimsResolverOverride =
            ({String? expectedBusinessId}) async => {
              'uid': 'uid_amina',
              'businessId': 'biz_doha_01',
              'branchId': 'ALL',
              'role': 'BOSS',
              'permissions': ['documents.write'],
            };

        // documentApprove strictly requires documents.approve, not documents.write
        final res = await TrustedExecutionResolver.authorize(
          action: TrustedExecutionAction.documentApprove,
          expectedActorUid: 'uid_amina',
          businessId: 'biz_doha_01',
          branchId: 'MAIN',
        );
        expect(res.allowed, isFalse);
      },
    );

    test(
      '8. Valid UID, tenant, branch & authoritative permission allows precheck',
      () async {
        TrustedExecutionResolver.claimsResolverOverride =
            ({String? expectedBusinessId}) async => {
              'uid': 'uid_amina',
              'businessId': 'biz_doha_01',
              'branchId': 'ALL',
              'role': 'BOSS',
              'permissions': ['documents.write', 'documents.approve'],
            };

        final res = await TrustedExecutionResolver.authorize(
          action: TrustedExecutionAction.documentApprove,
          expectedActorUid: 'uid_amina',
          businessId: 'biz_doha_01',
          branchId: 'MAIN',
        );
        expect(res.allowed, isTrue);
        expect(res.decision, TrustedExecutionDecision.allowed);
      },
    );
  });
}
