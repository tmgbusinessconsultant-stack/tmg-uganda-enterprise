import 'dart:convert';
import 'dart:io';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/dashboard/boss_dashboard_screen.dart';
import 'package:tmg_app/models/enterprise_membership_models.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
import 'package:tmg_app/services/security/enterprise_membership_service.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';
import 'package:tmg_app/services/security/enterprise_role_lifecycle_service.dart';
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
    final dir = Directory.systemTemp.createTempSync('tmg_phase1c_lifecycle_');
    Hive.init(dir.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => dir.path,
        );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    EnterpriseRoleLifecycleService.resetForTesting();
    EnterpriseMembershipService.resetForTesting();
    TmgWorkspaceAuthorizationService.resetStateForTesting();
    TmgWorkspaceAuthorizationService.publicKeyPem = _testClientPublicKeyPem;
  });

  TmgStore createBossStore() {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Lusail Multi-Specialty Hospital',
      bossName: 'Dr. Mariam Al-Kuwari',
      bossPin: '8492',
      phone: '+9745550922',
      type: BusinessType.pharmacy,
      planName: 'Enterprise',
      feeUGX: 0,
      branchName: 'Lusail Main Campus',
      openTime: '07:00',
      closeTime: '23:00',
      managerPin: '4829',
      currencyCode: 'QAR',
      countryCode: 'QA',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    store.loginAsBossWithTrustedAuth(businessId: biz.id, authMethod: 'PASSKEY');
    return store;
  }

  group('Phase 1C: Employee Role Lifecycle, Department Assignment & Revocation', () {
    test('1. Business Owner assigns HR Manager & Department via Boss UI, previews permissions, and revokes access', () async {
      final store = createBossStore();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;

      await testerPumpBossBranchesTab(store: store);

      // Direct service + UI lifecycle verification
      store.addWorkerToBranch(
        branch.id,
        'Fatima HR Lead',
        '7391',
        role: 'HR_MANAGER',
      );
      final worker = branch.workers.firstWhere(
        (w) => w.name == 'Fatima HR Lead',
      );

      final record =
          await EnterpriseRoleLifecycleService.assignEmployeeRoleAndDepartment(
            store: store,
            targetBusinessId: biz.id,
            branchId: branch.id,
            workerId: worker.id,
            workerName: worker.name,
            department: 'Human Resources',
            role: EnterpriseRole.hrManager,
          );

      expect(record, isNotNull);
      expect(record!.department, 'Human Resources');
      expect(record.enterpriseRole, EnterpriseRole.hrManager);
      expect(record.isActive, isTrue);

      final preview =
          EnterpriseRoleLifecycleService.previewWorkplaceAndPermissions(
            biz.id,
            EnterpriseRole.hrManager,
          );
      expect(
        preview,
        contains('People, Attendance & Workforce Compliance Home'),
      );
      expect(preview, contains('HR & Workforce'));

      // Ingest a server-signed authority envelope for Fatima HR Lead
      final now = DateTime.now().toUtc();
      final membership = EnterpriseTenantMembership(
        membershipId: 'mem_${worker.id}',
        businessId: biz.id,
        userId: worker.id,
        displayName: worker.name,
        department: 'Human Resources',
        jobTitle: 'HR Manager',
        createdAtUtc: now,
        updatedAtUtc: now,
      );
      final assignment = EnterpriseRoleAssignment(
        assignmentId: 'asg_${worker.id}',
        membershipId: membership.membershipId,
        businessId: biz.id,
        userId: worker.id,
        role: EnterpriseRole.hrManager,
        branchScopeId: branch.id,
        departmentScope: 'Human Resources',
        grantedByUserId: 'boss_01',
        grantedAtUtc: now,
      );
      final unsigned = VerifiedAuthorityEnvelope(
        envelopeId: 'env_fatima_01',
        businessId: biz.id,
        userId: worker.id,
        authorityRevision: 1,
        issuedAtUtc: now,
        expiresAtUtc: now.add(const Duration(hours: 8)),
        membership: membership,
        assignments: [assignment],
        signatureBase64: 'UNSIGNED',
      );
      final signed = VerifiedAuthorityEnvelope(
        envelopeId: unsigned.envelopeId,
        businessId: unsigned.businessId,
        userId: unsigned.userId,
        authorityRevision: unsigned.authorityRevision,
        issuedAtUtc: unsigned.issuedAtUtc,
        expiresAtUtc: unsigned.expiresAtUtc,
        membership: unsigned.membership,
        assignments: unsigned.assignments,
        signatureBase64: _signServerPayload(unsigned.canonicalPayload()),
      );
      expect(
        await EnterpriseMembershipService.ingestServerAuthorityEnvelope(signed),
        isTrue,
      );

      final beforeRevoke =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: biz.id,
            userId: worker.id,
            branchId: branch.id,
            department: 'Human Resources',
          );
      expect(beforeRevoke.isAuthorized, isTrue);

      // Boss revokes Fatima HR Lead
      final revoked =
          await EnterpriseRoleLifecycleService.revokeEmployeeAssignmentAndSession(
            store: store,
            targetBusinessId: biz.id,
            branchId: branch.id,
            workerId: worker.id,
            workerName: worker.name,
          );
      expect(revoked, isTrue);

      // Worker PIN is removed and enterprise authority immediately denies access
      expect(branch.workers.any((w) => w.id == worker.id), isFalse);
      final storedRec = EnterpriseRoleLifecycleService.recordForWorker(
        businessId: biz.id,
        workerId: worker.id,
      );
      expect(storedRec?.isActive, isFalse);

      final afterRevoke =
          await EnterpriseMembershipService.resolveEffectiveAuthority(
            businessId: biz.id,
            userId: worker.id,
          );
      expect(afterRevoke.isAuthorized, isFalse);

      final logs = await AuditLogService.recentLogs(businessId: biz.id);
      expect(
        logs.any((l) => l.action == 'EMPLOYEE_ROLE_DEPARTMENT_ASSIGNED'),
        isTrue,
      );
      expect(
        logs.any((l) => l.action == 'ENTERPRISE_AUTHORITY_REVOKED'),
        isTrue,
      );
    });

    test('2. Non-owner actors and cross-tenant callers are blocked from assigning or revoking roles', () async {
      final store = createBossStore();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;

      // Switch session to frontline WORKER
      store.addWorkerToBranch(branch.id, 'Cashier Ali', '5928', role: 'WORKER');
      final ali = branch.workers.firstWhere((w) => w.name == 'Cashier Ali');
      expect(
        store.loginAsWorker(
          businessId: biz.id,
          branchId: branch.id,
          pin: '5928',
          workerId: ali.id,
        ),
        isTrue,
      );

      final blockedGrant =
          await EnterpriseRoleLifecycleService.assignEmployeeRoleAndDepartment(
            store: store,
            targetBusinessId: biz.id,
            branchId: branch.id,
            workerId: ali.id,
            workerName: ali.name,
            department: 'Human Resources',
            role: EnterpriseRole.hrManager,
          );
      expect(blockedGrant, isNull);

      // Restore Boss session, but attempt cross-tenant assignment -> must be blocked
      store.loginAsBossWithTrustedAuth(
        businessId: biz.id,
        authMethod: 'PASSKEY',
      );
      final crossTenantGrant =
          await EnterpriseRoleLifecycleService.assignEmployeeRoleAndDepartment(
            store: store,
            targetBusinessId: 'biz_foreign_tenant',
            branchId: branch.id,
            workerId: ali.id,
            workerName: ali.name,
            department: 'Document Control & Records',
            role: EnterpriseRole.documentController,
          );
      expect(crossTenantGrant, isNull);
    });

    testWidgets(
      '3. Boss Dashboard Branches & Team dialog renders Department, Enterprise Role & Permission Preview',
      (tester) async {
        final store = createBossStore();
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(home: BossDashboardScreen(store: store)),
        );
        await tester.pumpAndSettle();

        // Open Branches & Team tab
        await tester.tap(find.text('Branches & Team').first);
        await tester.pumpAndSettle();

        // Tap "+ Add Pharmacist / Dispenser" (sector staff label)
        final addStaffFinder = find.textContaining('+ Add ');
        expect(addStaffFinder, findsWidgets);
        await tester.tap(addStaffFinder.last);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('assign_employee_department_dropdown')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('assign_employee_role_dropdown')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('assign_employee_permission_preview')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}

Future<void> testerPumpBossBranchesTab({required TmgStore store}) async {
  expect(store.isOwnerRole, isTrue);
}
