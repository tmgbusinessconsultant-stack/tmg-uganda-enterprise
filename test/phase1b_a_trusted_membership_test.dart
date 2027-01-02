import 'dart:convert';
import 'dart:io';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/models/enterprise_membership_models.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
import 'package:tmg_app/services/security/enterprise_membership_service.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';
import 'package:tmg_app/services/security/tmg_workspace_authorization_service.dart';

const String _testServerPrivateKeyPem = '''
-----BEGIN PRIVATE KEY-----
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCfEAmwWBtvNToC
/qxc495FJd5kEv4Jdv/YGlXaNdF+lVgqBQM2Imy792+RdgHCDI6lOYeOqrY4qPM0
oQEeaUE9/t6iIaeGpsVVMimHDbX+FCffhRDWHacpIkXgUpKLLzyWlULG6pC9U4iM
yKMdYbwPMFwEPtyhAH66OpUPKhUZ0KUUbl6zxQzhfCr8aaOFlcfmT4ifGPpL+X0E
ZME29TNpYz7NzQo0l36zlnRqf6OwTtdCJg8gECXjEKVx1yiwdM9kh6yBrHqZ4jGK
tS5EaYzJ9RPIWpvGhv+dX5CxLjYNEYaSMZbCPLCPu07uLc8VQ8urYrsLDviaUrqU
9YRsswzvAgMBAAECggEAEVOq6oW+f0+6AQeC+R9tX/TvE9Gp0Jgg6IZ94aZJKtPT
5cfkAKqhU5xxj9Pd/yhlBYSNyrG35dYpoAsF1y06CSnRULH/0MAr8MrlESwiLgo+
CbAyFFDom6d7GyODiRvdKr4Zpxd4KteFoWhdtF6oILNw4pmCaRtnspudDyjTYZtX
vmSTGyoqTyRDMcCcd+X1GAAQgQPzOR8vVnUdqqD0pwcDsPYt8HSVLhgXU5/cmalT
Rq0Py9c3rUYMtVG9f43zttehv9XHJF5CrtbE1IRCTcY2MJuP7PPiUSRvgs786hCP
CUpzR0J5zYjEMl7nb8zc129XELKN08MhTamyu8bJSQKBgQDYTpJdRy6DahG3nxMX
QXDXB5x7yyGUudF7eOmkKcFyDCMTw5VJrbNGQ7b35epQKkphSw/U4u6m8eC5Pzj5
l1WIawFxGJHJWlyQcA5Gc6HEMijTWo6v5vz/UJaM8s9O/Two46VdO9J46FVY6Mbi
UqnujOklw8JauOG9Xl1NkaJYmwKBgQC8QE7GA7m736yijhPy/CjHM+5zdGKJNmnT
zRZYHwCAkSaupQb8o+s54gobrAWYCDCIwWSrvLfMvUXMKX5Y73kqwsEzEw8J9X5r
dHamk76cKXnZH+IQN1RhuphwB7iYx2qb5zlVU5M8/yAwN0dgIV3ZF5VbL1vfvjFx
p/Ir1HLQPQKBgBb4wTKGzLnIGfmWO0DNAl7TwBqlh/tzgHvMa4Ozq4ehIliG/OPG
PrPHnTbWg/vfgeazQgspzo6MQYFq5XIcUEkclBqesVzg69OrEtkIjrV3Xj6T73Ne
5J94v4RYhQuueSUeiAFOyRtuESJQFk8S2FktPdV05L8dw1uJGf+S59rhAoGAdqeh
/zWB8GU/jwY2lMVTfpvBBIyrPwlJEvMFzm1cB6110Ea8bKl1LnrHHEIFFJq03L3p
EkZVI3t5bwIIXU4z9TvkQqkUpZZTJK+3ya7+Sbfq0WxDNS1qxl6yjoqPU9z92V6Y
yKtw9tVoGHv/RRxC5v7yaRMkuZZL2/ObtPynkZECgYEAp1Q4QoDBRStiAmjPoSgI
3zZGmMQhvunuwHpIrSccVEzLCK6KwzH3dv49hpJL3w6vEMLPOHUAqAL6cmAU28Ap
3TROhQ5P8QusRRaYQizYCxJIIMLx5ndhehqQyPOZ4A0+Ql2qowrl05uyrGVEfaz2
rYnaF2Jis0V0puShdX2qScs=
-----END PRIVATE KEY-----
''';

const String _testClientPublicKeyPem = '''
-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAnxAJsFgbbzU6Av6sXOPe
RSXeZBL+CXb/2BpV2jXRfpVYKgUDNiJsu/dvkXYBwgyOpTmHjqq2OKjzNKEBHmlB
Pf7eoiGnhqbFVTIphw21/hQn34UQ1h2nKSJF4FKSiy88lpVCxuqQvVOIjMijHWG8
DzBcBD7coQB+ujqVDyoVGdClFG5es8UM4Xwq/GmjhZXH5k+Inxj6S/l9BGTBNvUz
aWM+zc0KNJd+s5Z0an+jsE7XQiYPIBAl4xClcdcosHTPZIesgax6meIxirUuRGmM
yfUTyFqbxob/nV+QsS42DRGGkjGWwjywj7tO7i3PFUPLq2K7Cw74mlK6lPWEbLMM
7wIDAQAB
-----END PUBLIC KEY-----
''';

String _signServerPayload(String canonicalPayload) {
  final parser = enc.RSAKeyParser();
  final dynamic privKey = parser.parse(_testServerPrivateKeyPem);
  final signer = enc.Signer(
    enc.RSASigner(enc.RSASignDigest.SHA256, privateKey: privKey),
  );
  return signer
      .signBytes(Uint8List.fromList(utf8.encode(canonicalPayload)))
      .base64;
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync('tmg_phase1b_a_');
    Hive.init(dir.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => dir.path,
        );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    EnterpriseMembershipService.resetForTesting();
    TmgWorkspaceAuthorizationService.resetStateForTesting();
    TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;
  });

  VerifiedAuthorityEnvelope buildSignedEnvelope({
    String envelopeId = 'env_001',
    String businessId = 'biz_doha_01',
    String userId = 'usr_amina_01',
    String displayName = 'Amina Al-Thani',
    String department = 'Human Resources',
    String jobTitle = 'HR Manager',
    MembershipStatus membershipStatus = MembershipStatus.active,
    int authorityRevision = 1,
    DateTime? issuedAtUtc,
    DateTime? expiresAtUtc,
    int offlineGraceMinutes = 60,
    List<EnterpriseRoleAssignment>? customAssignments,
  }) {
    final now = (issuedAtUtc ?? DateTime.now().toUtc()).toUtc();
    final exp = (expiresAtUtc ?? now.add(const Duration(hours: 8))).toUtc();
    final membership = EnterpriseTenantMembership(
      membershipId: 'mem_$userId',
      businessId: businessId,
      userId: userId,
      displayName: displayName,
      verifiedEmail: 'amina@dohaclinic.qa',
      department: department,
      jobTitle: jobTitle,
      status: membershipStatus,
      createdAtUtc: now.subtract(const Duration(days: 30)),
      updatedAtUtc: now,
    );
    final assignments =
        customAssignments ??
        [
          EnterpriseRoleAssignment(
            assignmentId: 'asg_hr_01',
            membershipId: membership.membershipId,
            businessId: businessId,
            userId: userId,
            role: EnterpriseRole.hrManager,
            branchScopeId: 'ALL',
            departmentScope: 'Human Resources',
            grantedByUserId: 'usr_boss_01',
            grantedAtUtc: now.subtract(const Duration(days: 1)),
          ),
        ];
    final unsigned = VerifiedAuthorityEnvelope(
      envelopeId: envelopeId,
      businessId: businessId,
      userId: userId,
      authorityRevision: authorityRevision,
      issuedAtUtc: now,
      expiresAtUtc: exp,
      offlineGraceMinutes: offlineGraceMinutes,
      membership: membership,
      assignments: assignments,
      signatureBase64: 'UNSIGNED',
    );
    final sig = _signServerPayload(unsigned.canonicalPayload());
    return VerifiedAuthorityEnvelope(
      envelopeId: unsigned.envelopeId,
      businessId: unsigned.businessId,
      userId: unsigned.userId,
      authorityRevision: unsigned.authorityRevision,
      issuedAtUtc: unsigned.issuedAtUtc,
      expiresAtUtc: unsigned.expiresAtUtc,
      offlineGraceMinutes: unsigned.offlineGraceMinutes,
      membership: unsigned.membership,
      assignments: unsigned.assignments,
      signatureBase64: sig,
    );
  }

  group('Phase 1B-A: Trusted Enterprise Membership, Asymmetric Signature & Revocation', () {
    test('1. Valid server-signed authority envelope is accepted and resolves scoped HR permissions', () async {
      final env = buildSignedEnvelope();
      final ingested =
          await EnterpriseMembershipService.ingestServerAuthorityEnvelope(env);
      expect(ingested, isTrue);

      final decision =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
            department: 'Human Resources',
          );
      expect(decision.isAuthorized, isTrue);
      expect(decision.activeRoles, contains(EnterpriseRole.hrManager));
      expect(
        decision.canPerform(
          EnterpriseModule.hrWorkforce,
          PermissionAction.approve,
        ),
        isTrue,
      );
      expect(
        decision.canPerform(
          EnterpriseModule.accountingGl,
          PermissionAction.delete,
        ),
        isFalse,
      );
    });

    test('2. Tampered local Hive assignment cannot elevate privileges (RSA signature fails closed)', () async {
      final env = buildSignedEnvelope();
      await EnterpriseMembershipService.ingestServerAuthorityEnvelope(env);

      // Simulate an attacker editing the local Hive cache to escalate role to BOSS
      final box = await Hive.openBox<String>(
        'tmg_signed_authority_envelopes_v1',
      );
      final raw = jsonDecode(
        box.get('biz_doha_01::usr_amina_01')!,
      ) as Map<String, dynamic>;
      (raw['assignments'] as List).first['role'] = 'BOSS';
      await box.put('biz_doha_01::usr_amina_01', jsonEncode(raw));

      final decision =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
          );
      expect(decision.isAuthorized, isFalse);
      expect(decision.denialReason, contains('signature verification failed'));
    });

    test('3. Cross-tenant authority resolution is strictly denied', () async {
      final env = buildSignedEnvelope(businessId: 'biz_tenant_a');
      await EnterpriseMembershipService.ingestServerAuthorityEnvelope(env);

      final crossTenant =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_tenant_b',
            userId: 'usr_amina_01',
          );
      expect(crossTenant.isAuthorized, isFalse);
    });

    test(
      '4. Expired or suspended membership/envelope is rejected fail-closed',
      () async {
        final now = DateTime.now().toUtc();
        final expiredEnv = buildSignedEnvelope(
          envelopeId: 'env_expired',
          issuedAtUtc: now.subtract(const Duration(hours: 10)),
          expiresAtUtc: now.subtract(const Duration(hours: 2)),
          offlineGraceMinutes: 30,
        );
        await EnterpriseMembershipService.ingestServerAuthorityEnvelope(
          expiredEnv,
        );

        final expiredDecision =
            await EnterpriseMembershipService.resolveEffectiveAuthority(
              businessId: 'biz_doha_01',
              userId: 'usr_amina_01',
              isOffline: true,
              nowUtc: now,
            );
        expect(expiredDecision.isAuthorized, isFalse);
        expect(expiredDecision.denialReason, contains('expired'));

        final suspendedEnv = buildSignedEnvelope(
          envelopeId: 'env_suspended',
          membershipStatus: MembershipStatus.suspended,
        );
        await EnterpriseMembershipService.ingestServerAuthorityEnvelope(
          suspendedEnv,
        );
        final suspendedDecision =
            await EnterpriseMembershipService.resolveEffectiveAuthority(
              businessId: 'biz_doha_01',
              userId: 'usr_amina_01',
            );
        expect(suspendedDecision.isAuthorized, isFalse);
      },
    );

    test('5. Server revocation immediately invalidates authority and blocks stale revision replays', () async {
      final envRev2 = buildSignedEnvelope(
        envelopeId: 'env_rev2',
        authorityRevision: 2,
      );
      await EnterpriseMembershipService.ingestServerAuthorityEnvelope(envRev2);

      await EnterpriseMembershipService.applyServerRevocationEvent(
        businessId: 'biz_doha_01',
        targetUserId: 'usr_amina_01',
        newAuthorityRevision: 3,
        revokedByUserId: 'usr_boss_01',
        revokedByRoleCode: 'BOSS',
        revokedEnvelopeId: 'env_rev2',
      );

      final afterRevoke =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
          );
      expect(afterRevoke.isAuthorized, isFalse);

      // Replaying old rev-2 signed envelope must be rejected
      final replayAccepted =
          await EnterpriseMembershipService.ingestServerAuthorityEnvelope(
            envRev2,
          );
      expect(replayAccepted, isFalse);

      final logs = await AuditLogService.recentLogs(businessId: 'biz_doha_01');
      expect(
        logs.any((l) => l.action == 'ENTERPRISE_AUTHORITY_REVOKED'),
        isTrue,
      );
    });

    test('6. Multi-role assignments resolve within branch/department scope and enforce separation-of-duties', () async {
      final now = DateTime.now().toUtc();
      final multiRoleEnv = buildSignedEnvelope(
        envelopeId: 'env_multirole',
        customAssignments: [
          EnterpriseRoleAssignment(
            assignmentId: 'asg_hr_branch1',
            membershipId: 'mem_usr_amina_01',
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
            role: EnterpriseRole.hrManager,
            branchScopeId: 'BR-01',
            departmentScope: 'Human Resources',
            grantedByUserId: 'usr_boss_01',
            grantedAtUtc: now,
          ),
          EnterpriseRoleAssignment(
            assignmentId: 'asg_auditor_sox',
            membershipId: 'mem_usr_amina_01',
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
            role: EnterpriseRole.auditorReadOnly,
            branchScopeId: 'BR-01',
            departmentScope: 'Human Resources',
            grantedByUserId: 'usr_boss_01',
            grantedAtUtc: now,
          ),
        ],
      );
      await EnterpriseMembershipService.ingestServerAuthorityEnvelope(
        multiRoleEnv,
      );

      // Wrong branch BR-02 must deny access
      final wrongBranch =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
            branchId: 'BR-02',
            department: 'Human Resources',
          );
      expect(wrongBranch.isAuthorized, isFalse);

      // Matching branch BR-01 enforces separation-of-duties (auditorReadOnly blocks mutations)
      final rightBranch =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
            branchId: 'BR-01',
            department: 'Human Resources',
          );
      expect(rightBranch.isAuthorized, isTrue);
      expect(
        rightBranch.canPerform(
          EnterpriseModule.hrWorkforce,
          PermissionAction.view,
        ),
        isTrue,
      );
      expect(
        rightBranch.canPerform(
          EnterpriseModule.hrWorkforce,
          PermissionAction.approve,
        ),
        isFalse,
      );
    });

    test('7. Role grant validation blocks non-owner self-escalation and cross-tenant grants', () async {
      final hrEnv = buildSignedEnvelope();
      await EnterpriseMembershipService.ingestServerAuthorityEnvelope(hrEnv);
      final hrDecision =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_doha_01',
            userId: 'usr_amina_01',
          );

      // HR Manager cannot grant themselves BOSS or another role
      final selfGrant = EnterpriseMembershipService.validateRoleGrantRequest(
        grantor: hrDecision,
        targetBusinessId: 'biz_doha_01',
        targetUserId: 'usr_amina_01',
        targetRole: EnterpriseRole.bossOwner,
      );
      expect(selfGrant.isValid, isFalse);

      // Verified Business Owner can grant within their own tenant, but not another tenant
      final now = DateTime.now().toUtc();
      final bossEnv = buildSignedEnvelope(
        envelopeId: 'env_boss_01',
        userId: 'usr_boss_01',
        displayName: 'Dr. Khalid',
        department: 'Executive',
        jobTitle: 'Owner',
        customAssignments: [
          EnterpriseRoleAssignment(
            assignmentId: 'asg_boss_01',
            membershipId: 'mem_usr_boss_01',
            businessId: 'biz_doha_01',
            userId: 'usr_boss_01',
            role: EnterpriseRole.bossOwner,
            grantedByUserId: 'usr_boss_01',
            grantedAtUtc: now,
          ),
        ],
      );
      await EnterpriseMembershipService.ingestServerAuthorityEnvelope(bossEnv);
      final bossDecision =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: 'biz_doha_01',
            userId: 'usr_boss_01',
          );

      final validOwnerGrant =
          EnterpriseMembershipService.validateRoleGrantRequest(
            grantor: bossDecision,
            targetBusinessId: 'biz_doha_01',
            targetUserId: 'usr_doc_01',
            targetRole: EnterpriseRole.documentController,
          );
      expect(validOwnerGrant.isValid, isTrue);

      final crossTenantOwnerGrant =
          EnterpriseMembershipService.validateRoleGrantRequest(
            grantor: bossDecision,
            targetBusinessId: 'biz_other_tenant',
            targetUserId: 'usr_doc_01',
            targetRole: EnterpriseRole.documentController,
          );
      expect(crossTenantOwnerGrant.isValid, isFalse);
    });
  });
}
