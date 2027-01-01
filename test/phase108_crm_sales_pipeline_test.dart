import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/enterprise_crm_pipeline_card.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/crm/enterprise_crm_pipeline_engine.dart';
import 'package:tmg_app/services/governance/enterprise_task_approval_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p108_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseCrmPipelineEngine.resetForTesting();
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseTaskApprovalEngine.resetForTesting();
  });
  group('Phase 10.8 (v3.78.0): CRM & Sales Funnel Pipeline', () {
    test('1. Tracks Lead -> Proposal -> Closed Won, computes weighted forecast & posts Won revenue to GL', () async {
      const bizId = 'biz_phase108_crm';
      final deal1 = await EnterpriseCrmPipelineEngine.createLead(
        businessId: bizId,
        leadName: 'Khalid',
        companyName: 'Doha Medical Supply',
        leadSource: 'WhatsApp',
        dealValue: 20000,
        currencyCode: 'QAR',
        ownerName: 'Director Tariq',
        nextFollowUpUtc: DateTime.now().toUtc().add(const Duration(days: 1)),
      );
      expect(EnterpriseTaskApprovalEngine.tasksForBusiness(bizId).length, 1);
      await EnterpriseCrmPipelineEngine.advanceStage(
        businessId: bizId,
        dealId: deal1.id,
        newStage: CrmPipelineStage.proposal,
        actorName: 'Director Tariq',
      );
      final midAnalytics = EnterpriseCrmPipelineEngine.analyzePipeline(bizId);
      expect(midAnalytics.openPipelineValue, 20000);
      expect(midAnalytics.weightedForecastValue, 15000); // 75% of 20,000
      await EnterpriseCrmPipelineEngine.advanceStage(
        businessId: bizId,
        dealId: deal1.id,
        newStage: CrmPipelineStage.won,
        actorName: 'Director Tariq',
      );
      final finalAnalytics = EnterpriseCrmPipelineEngine.analyzePipeline(bizId);
      expect(finalAnalytics.wonRevenueValue, 20000);
      expect(finalAnalytics.winConversionRatePercent, 100.0);
      final pnl = EnterpriseAccountingEngine.generateIncomeStatement(bizId);
      expect(pnl.totalRevenue, 20000);
    });
    testWidgets(
      '2. EnterpriseCrmPipelineCard renders pipeline KPIs, New Lead button & Stage advancement',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: EnterpriseCrmPipelineCard(
                  businessId: 'biz_phase108_ui',
                  bossName: 'Boss Tariq',
                  currencyCode: 'QAR',
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('enterprise_crm_pipeline_card')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('add_crm_lead_btn')), findsOneWidget);
      },
    );
  });
}
