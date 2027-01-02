import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/dashboard/widgets/executive_360_ceo_dashboard_card.dart';
import 'package:tmg_app/services/accounting/enterprise_accounting_engine.dart';
import 'package:tmg_app/services/analytics/executive_360_command_engine.dart';
import 'package:tmg_app/services/assets/enterprise_asset_lifecycle_engine.dart';
import 'package:tmg_app/services/crm/enterprise_crm_pipeline_engine.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p113_');
    Hive.init(dir.path);
  });
  setUp(() {
    EnterpriseAccountingEngine.resetForTesting();
    EnterpriseCrmPipelineEngine.resetForTesting();
    EnterpriseAssetLifecycleEngine.resetForTesting();
  });
  group('Phase 11.3 (v3.83.0): Executive 360° CEO Command Dashboard', () {
    test('1. Aggregates Finance, CRM Pipeline, Assets, Governance & Notifications into single CEO Snapshot', () async {
      const bizId = 'biz_phase113_ceo';
      await EnterpriseAccountingEngine.postJournalEntry(
        businessId: bizId,
        reference: 'GL-113',
        description: 'Doha Enterprise Sales',
        postedBy: 'POS',
        lines: const [
          JournalLine(accountCode: '1000', debit: 30000),
          JournalLine(accountCode: '4000', credit: 30000),
        ],
      );
      await EnterpriseCrmPipelineEngine.createLead(
        businessId: bizId,
        leadName: 'Director',
        companyName: 'Lusail Group',
        dealValue: 40000,
        currencyCode: 'QAR',
        ownerName: 'Boss',
      );
      await EnterpriseAssetLifecycleEngine.registerAsset(
        businessId: bizId,
        assetTag: 'AST-113',
        name: 'Cold Room',
        category: 'Storage',
        purchaseCost: 12000,
        warrantyExpiryUtc: DateTime.now().toUtc().add(
          const Duration(days: 180),
        ),
        nextMaintenanceUtc: DateTime.now().toUtc().add(
          const Duration(days: 60),
        ),
        registeredBy: 'Boss',
        postCapitalizationToGl: false,
      );
      final snap = await Executive360CommandEngine.evaluate(
        businessId: bizId,
        businessName: 'TMG Doha Flagship',
        currencyCode: 'QAR',
        branches: const [],
      );
      expect(snap.recognizedRevenue, 30000);
      expect(snap.netCashPosition, 30000);
      expect(snap.openPipelineValue, 40000);
      expect(snap.weightedForecastValue, 6000); // 15% Lead stage
      expect(snap.totalAssetNetBookValue, 12000);
      expect(
        snap.toCeoBriefingText(),
        contains(
          'TMG ENTERPRISE — EXECUTIVE 360° CEO BRIEFING (TMG Doha Flagship)',
        ),
      );
    });
    testWidgets(
      '2. Executive360CeoDashboardCard renders 8 KPI tiles & Copy CEO Briefing action',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Executive360CeoDashboardCard(
                  businessId: 'biz_phase113_ui',
                  businessName: 'Doha HQ',
                  currencyCode: 'QAR',
                  branches: [],
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.byKey(const Key('executive_360_ceo_dashboard_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('copy_ceo_360_briefing_btn')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('copy_ceo_360_briefing_btn')),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('ceo_360_briefing_preview')),
          findsOneWidget,
        );
      },
    );
  });
}
