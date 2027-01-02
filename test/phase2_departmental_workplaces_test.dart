import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/enterprise/role_tailored_workspace_screen.dart';
import 'package:tmg_app/services/hr/enterprise_hr_workforce_engine.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_phase2_workplaces_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  TmgStore seedStore() {
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Al-Rayyan International Academy',
      bossName: 'Prof. Tariq Al-Ansari',
      bossPin: '8492',
      phone: '+9745550933',
      type: BusinessType.school,
      planName: 'Enterprise',
      feeUGX: 0,
      branchName: 'Main Campus',
      openTime: '07:00',
      closeTime: '17:00',
      managerPin: '4829',
      currencyCode: 'QAR',
      countryCode: 'QA',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    store.addWorkerToBranch(
      biz.branches.first.id,
      'Nadia Bursar',
      '6194',
      role: 'WORKER',
    );
    return store;
  }

  TmgUserContext verifiedContext({
    required String businessId,
    required String userId,
    required String userName,
    required String roleCode,
  }) {
    return TmgUserContext(
      userId: userId,
      userName: userName,
      roleCode: roleCode,
      businessId: businessId,
      permissions: TmgUserContext.permissionsForRole(roleCode),
    );
  }

  group(
    'Phase 2: Role-Specific Departmental Workplaces & HR Audit Attribution',
    () {
      testWidgets(
        '1. HR Manager workplace renders HR Operations & Policies tabs and real employee roster',
        (tester) async {
          final store = seedStore();
          final biz = store.activeBusiness;

          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: RoleTailoredWorkspaceScreen(
                businessId: biz.id,
                actorName: 'Amina HR Director',
                roleCode: 'HR_MANAGER',
                currencyCode: 'QAR',
                store: store,
                currentUser: verifiedContext(
                  businessId: biz.id,
                  userId: 'usr_hr_amina',
                  userName: 'Amina HR Director',
                  roleCode: 'HR_MANAGER',
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));

          expect(
            find.text('Human Resources & Workforce Workplace'),
            findsOneWidget,
          );
          expect(find.text('HR Operations'), findsWidgets);
          expect(find.text('HR Policies & Docs'), findsWidgets);
          expect(find.text('Nadia Bursar'), findsWidgets);
          expect(tester.takeException(), isNull);
        },
      );

      test('2. HR leave approval attributes audit log to HR_MANAGER and blocks unauthorized AUDITOR', () async {
        final store = seedStore();
        final biz = store.activeBusiness;

        final leave = await EnterpriseHrWorkforceEngine.submitLeaveRequest(
          businessId: biz.id,
          workerId: biz.branches.first.workers.first.id,
          workerName: 'Nadia Bursar',
          leaveType: 'ANNUAL',
          daysRequested: 3,
        );

        await expectLater(
          EnterpriseHrWorkforceEngine.decideLeaveRequest(
            businessId: biz.id,
            leaveId: leave.id,
            approve: true,
            decidedBy: 'External Auditor',
            actorRole: 'AUDITOR',
          ),
          throwsA(isA<RbacAccessDeniedException>()),
        );

        final approved = await EnterpriseHrWorkforceEngine.decideLeaveRequest(
          businessId: biz.id,
          leaveId: leave.id,
          approve: true,
          decidedBy: 'Amina HR Director',
          actorRole: 'HR_MANAGER',
        );
        expect(approved, isTrue);

        final logs = await AuditLogService.recentLogs(businessId: biz.id);
        final leaveLog = logs.firstWhere((l) => l.action == 'LEAVE_APPROVED');
        expect(leaveLog.actorName, 'Amina HR Director');
        expect(leaveLog.actorRole, 'HR_MANAGER');
      });

      testWidgets(
        '3. Document Controller workplace renders dedicated Document Register & Retention tabs on 375x812 Phone without overflow',
        (tester) async {
          final store = seedStore();
          final biz = store.activeBusiness;

          tester.view.physicalSize = const Size(375, 812);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: RoleTailoredWorkspaceScreen(
                businessId: biz.id,
                actorName: 'Huda Records Lead',
                roleCode: 'DOCUMENT_CONTROLLER',
                currencyCode: 'QAR',
                store: store,
                currentUser: verifiedContext(
                  businessId: biz.id,
                  userId: 'usr_doc_huda',
                  userName: 'Huda Records Lead',
                  roleCode: 'DOCUMENT_CONTROLLER',
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));

          expect(
            find.text('Document Control & Records Center'),
            findsOneWidget,
          );
          expect(find.text('Document Register'), findsWidgets);
          expect(find.text('Retention & Legal Holds'), findsWidgets);
          expect(
            find.byKey(const Key('enterprise_hr_workforce_card')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        '4. Accounting Manager workplace renders Treasury & General Ledger navigation and distinguishes unprovisioned treasury accounts',
        (tester) async {
          final store = seedStore();
          final biz = store.activeBusiness;

          tester.view.physicalSize = const Size(1280, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: RoleTailoredWorkspaceScreen(
                businessId: biz.id,
                actorName: 'Omar Financial Controller',
                roleCode: 'ACCOUNTING_MANAGER',
                currencyCode: 'QAR',
                store: store,
                currentUser: verifiedContext(
                  businessId: biz.id,
                  userId: 'usr_fin_omar',
                  userName: 'Omar Financial Controller',
                  roleCode: 'ACCOUNTING_MANAGER',
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 200));

          expect(
            find.text('Finance, Treasury & General Ledger Workplace'),
            findsOneWidget,
          );
          expect(find.text('Treasury & Settlements'), findsWidgets);
          expect(find.text('General Ledger'), findsWidgets);
          expect(find.text('NOT CONFIGURED'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    },
  );
}
