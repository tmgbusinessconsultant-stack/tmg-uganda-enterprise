import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/services/enterprise_document_center_service.dart';
import 'package:tmg_app/features/dashboard/widgets/customer_success_adoption_card.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';
import 'package:tmg_app/services/hr/enterprise_hr_workforce_engine.dart';
import 'package:tmg_app/services/platform_core/customer_success_adoption_engine.dart';
import 'package:tmg_app/services/platform_core/enterprise_blueprint_and_editions.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_v460_');
    Hive.init(dir.path);
  });
  setUp(() {
    CustomerSuccessAdoptionEngine.resetForTesting();
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseHrWorkforceEngine.resetForTesting();
    EnterpriseTaskApprovalEngine.resetForTesting();
  });
  group('v4.6.0: Customer Success & Adoption Analytics Engine', () {
    test('1. Computes Module Utilization Heatmap, Time-To-First-Value (TTFV) & Industry Validation Proof', () async {
      const bizId = 'biz_v46_doha_chem';
      final t0 = DateTime.utc(2026, 12, 1, 9, 0);
      CustomerSuccessAdoptionEngine.recordTenantCreated(
        bizId,
        createdAtUtc: t0,
      );
      await IndustryBlueprintRegistry.applyBlueprintToBusiness(
        businessId: bizId,
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
        bossName: 'Director Tariq',
      );
      await EnterpriseHrWorkforceEngine.clockIn(
        businessId: bizId,
        workerId: 'ENG-1',
        workerName: 'Process Lead',
      );
      CustomerSuccessAdoptionEngine.recordMilestone(
        bizId,
        employeeAtUtc: t0.add(const Duration(minutes: 12)),
      );
      final docs = EnterpriseDocumentCenterService.documentsForBusiness(bizId);
      final user = TmgUserContext(
        userId: '${bizId}_BOSS',
        userName: 'Director Tariq',
        roleCode: 'BOSS',
        businessId: bizId,
        branchId: 'MAIN',
        permissions: Set<DocumentPermission>.from(DocumentPermission.values),
      );
      await EnterpriseDocumentCenterService.approveAndSign(
        user: user,
        documentId: docs.first.id,
      );
      CustomerSuccessAdoptionEngine.recordMilestone(
        bizId,
        documentSignedAtUtc: t0.add(const Duration(minutes: 18)),
      );
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'GL-V46-1',
        description: 'Initial Capital',
        postedBy: 'Accountant',
        lines: const [
          JournalLine(accountCode: '1000', debit: 40000),
          JournalLine(accountCode: '3000', credit: 40000),
        ],
      );
      CustomerSuccessAdoptionEngine.recordMilestone(
        bizId,
        transactionAtUtc: t0.add(const Duration(minutes: 24)),
        dashboardViewedAtUtc: t0.add(const Duration(minutes: 31)),
      );
      CustomerSuccessAdoptionEngine.recordCsatScore(bizId, 9.6);
      final report = CustomerSuccessAdoptionEngine.generateValidationReport(
        businessId: bizId,
        businessName: 'Ras Laffan Process Services',
        industryCode: 'CHEMICAL_PROCESS_ENERGY',
        branchCount: 3,
      );
      expect(report.timeToFirstValueMinutes, 31);
      expect(report.customerSatisfactionOutOfTen, 9.6);
      expect(report.moduleHeatmap.length, 8);
      // CRM wasn't used yet -> flagged as needing training even though owned in Enterprise tier
      final crmMetric = report.moduleHeatmap.firstWhere(
        (m) => m.capability == EnterpriseCapability.crm,
      );
      expect(crmMetric.isOwnedInEdition, isTrue);
      expect(crmMetric.needsTraining, isTrue);
      expect(report.toProofSummaryText(), contains('Time-To-First-Value: 31m'));
    });
    test('2. Automatically creates Customer Success intervention tasks for dormant/under-adopted tenants', () async {
      const bizId = 'biz_v46_dormant_cs';
      final createdTasks =
          await CustomerSuccessAdoptionEngine.triggerCustomerSuccessInterventions(
            businessId: bizId,
            businessName: 'West Bay Clinic',
            industryCode: 'PHARMACY_HEALTHCARE',
          );
      expect(createdTasks, greaterThanOrEqualTo(2));
      expect(
        EnterpriseTaskApprovalEngine.tasksForBusiness(bizId).length,
        createdTasks,
      );
    });
    testWidgets(
      '3. CustomerSuccessAdoptionCard renders Adoption KPIs, Module Heatmap & CS Intervention button',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CustomerSuccessAdoptionCard(
                  businessId: 'biz_v46_ui',
                  businessName: 'Doha Flagship',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('customer_success_adoption_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('trigger_cs_interventions_btn')),
          findsOneWidget,
        );
        expect(
          find.text('MODULE UTILIZATION HEATMAP (OWNED VS ADOPTED)'),
          findsOneWidget,
        );
      },
    );
  });
}
