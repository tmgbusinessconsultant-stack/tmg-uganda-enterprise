import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/enterprise/role_tailored_workspace_screen.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/assets/enterprise_asset_lifecycle_engine.dart';
import 'package:tmg_app/services/backup/enterprise_disaster_recovery_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';
import 'package:tmg_app/services/hr/enterprise_hr_workforce_engine.dart';
import 'package:tmg_app/services/platform_core/enterprise_blueprint_and_editions.dart';
import 'package:tmg_app/services/platform_core/enterprise_tenant_health_and_routing.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_v440_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseAssetLifecycleEngine.resetForTesting();
    EnterpriseHrWorkforceEngine.resetForTesting();
    EnterpriseTaskApprovalEngine.resetForTesting();
    EnterpriseDisasterRecoveryEngine.resetForTesting();
  });
  group('v4.4.0 & v4.5.0: Tenant Health Engine & Automatic Role-Based Login Routing', () {
    test('1. Distinguishes dormant blueprint tenant (<= 30% DORMANT) from active healthy tenant (>= 85% HEALTHY)', () async {
      const dormantBiz = 'biz_v44_dormant';
      await IndustryBlueprintRegistry.applyBlueprintToBusiness(
        businessId: dormantBiz,
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
        bossName: 'Director Tariq',
      );
      final dormantHealth = EnterpriseTenantHealthEngine.evaluate(dormantBiz);
      expect(dormantHealth.healthStatus, 'DORMANT');
      expect(dormantHealth.overallHealthPercent, lessThan(45));
      expect(dormantHealth.interventionAlerts, isNotEmpty);
      // Active healthy tenant
      const activeBiz = 'biz_v44_active';
      await IndustryBlueprintRegistry.applyBlueprintToBusiness(
        businessId: activeBiz,
        industryCode: 'PHARMACY_HEALTHCARE',
        bossName: 'Director Tariq',
      );
      await EnterpriseHrWorkforceEngine.clockIn(
        businessId: activeBiz,
        workerId: 'PH-1',
        workerName: 'Pharmacist Amina',
      );
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: activeBiz,
        reference: 'GL-PH-1',
        description: 'Pharmacy Sales',
        postedBy: 'POS',
        lines: const [
          JournalLine(accountCode: '1000', debit: 12000),
          JournalLine(accountCode: '4000', credit: 12000),
        ],
      );
      final t = await EnterpriseTaskApprovalEngine.assignTask(
        businessId: activeBiz,
        title: 'Fridge Temp Check',
        assigneeName: 'Pharmacist Amina',
        dueAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
        assignedBy: 'Director Tariq',
        actor: EnterpriseGovernanceActor.verified(
          userId: '${activeBiz}_BOSS',
          name: 'Director Tariq',
          role: 'BOSS',
          businessId: activeBiz,
        ),
      );
      await EnterpriseTaskApprovalEngine.completeTask(
        businessId: activeBiz,
        taskId: t.id,
        completedBy: 'Pharmacist Amina',
        actor: EnterpriseGovernanceActor.verified(
          userId: '${activeBiz}_PH1',
          name: 'Pharmacist Amina',
          role: 'WORKER',
          businessId: activeBiz,
        ),
      );
      final docs = EnterpriseDocumentCenterService.documentsForBusiness(
        activeBiz,
      );
      final user = TmgUserContext.verified(
        userId: '${activeBiz}_BOSS',
        userName: 'Director Tariq',
        roleCode: 'BOSS',
        businessId: activeBiz,
        branchId: 'MAIN',
      );
      await EnterpriseDocumentCenterService.approveAndSign(
        user: user,
        documentId: docs.first.id,
      );
      await EnterpriseAssetLifecycleEngine.registerAsset(
        businessId: activeBiz,
        assetTag: 'VAC-01',
        name: 'Vaccine Chiller',
        category: 'Vaccine Chillers',
        purchaseCost: 8000,
        warrantyExpiryUtc: DateTime.now().toUtc().add(
          const Duration(days: 365),
        ),
        nextMaintenanceUtc: DateTime.now().toUtc().add(
          const Duration(days: 90),
        ),
        registeredBy: 'Director Tariq',
        postCapitalizationToGl: false,
      );
      final snap =
          await EnterpriseDisasterRecoveryEngine.capturePointInTimeSnapshot(
            businessId: activeBiz,
            label: 'Nightly PIT',
            statePayload: const {'ok': true},
            triggeredBy: 'Director Tariq',
          );
      await EnterpriseDisasterRecoveryEngine.runRecoveryDrill(
        businessId: activeBiz,
        snapshot: snap,
        executedBy: 'Director Tariq',
      );
      final healthy = EnterpriseTenantHealthEngine.evaluate(activeBiz);
      expect(healthy.healthStatus, 'HEALTHY');
      expect(healthy.overallHealthPercent, 100);
    });
    test('2. Resolves every enterprise role to its dedicated Login Home Workspace automatically', () {
      expect(
        RoleBasedLoginRouter.resolveForLogin(rawRoleCode: 'BOSS')
            .destinationRoute,
        RoleWorkspaceRoute.ceoExecutive360,
      );
      expect(
        RoleBasedLoginRouter.resolveForLogin(rawRoleCode: 'ACCOUNTING_MANAGER')
            .destinationRoute,
        RoleWorkspaceRoute.financialController,
      );
      expect(
        RoleBasedLoginRouter.resolveForLogin(rawRoleCode: 'HR_MANAGER')
            .destinationRoute,
        RoleWorkspaceRoute.hrWorkforce,
      );
      expect(
        RoleBasedLoginRouter.resolveForLogin(rawRoleCode: 'PROCUREMENT_MANAGER')
            .destinationRoute,
        RoleWorkspaceRoute.procurementHub,
      );
      expect(
        RoleBasedLoginRouter.resolveForLogin(rawRoleCode: 'COMPLIANCE_OFFICER')
            .destinationRoute,
        RoleWorkspaceRoute.complianceGovernance,
      );
      expect(
        RoleBasedLoginRouter.resolveForLogin(rawRoleCode: 'AUDITOR')
            .destinationRoute,
        RoleWorkspaceRoute.auditorEvidence,
      );
      expect(
        RoleBasedLoginRouter.resolveForLogin(rawRoleCode: 'WORKER')
            .destinationRoute,
        RoleWorkspaceRoute.frontlinePosField,
      );
    });
    testWidgets(
      '3. RoleTailoredWorkspaceScreen renders Accountant Financial Workspace on login',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: RoleTailoredWorkspaceScreen(
              businessId: 'biz_v45_acct_ui',
              actorName: 'Fatima CPA',
              roleCode: 'ACCOUNTING_MANAGER',
              currencyCode: 'QAR',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('role_tailored_workspace_screen')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Controller & Financial Statements Workspace'),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.byKey(const Key('enterprise_accounting_ledger_card')),
          findsOneWidget,
        );
      },
    );
  });
}
