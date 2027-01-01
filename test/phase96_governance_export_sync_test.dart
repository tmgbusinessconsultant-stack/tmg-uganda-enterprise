import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/localization/language_governance_engine.dart';
import 'package:tmg_app/features/dashboard/widgets/boss_language_and_scorecard_console.dart';
import 'package:tmg_app/services/governance/executive_governance_export_service.dart';
import 'package:tmg_app/services/security/audit_log_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('tmg_phase96_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await Hive.close();
    } catch (_) {}
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  setUp(() {
    LanguageGovernancePolicyStore.resetForTesting();
  });

  group('Phase 9.6 (v3.64.0): Executive Governance Export & Cross-Device Policy Sync', () {
    test('1. Builds valid JSON, CSV, and PDF exports from Scorecard & Policy state', () async {
      const bizId = 'biz_phase96_export';
      LanguageGovernancePolicyStore.setBusinessLanguagePolicy(
        businessId: bizId,
        defaultLanguage: SupportedLanguage.swahili,
        strictVerifiedOnly: true,
      );
      await AuditLogService.record(
        businessId: bizId,
        actorName: 'Director Musa',
        actorRole: 'BOSS',
        action: 'LAYOUT_PROPOSAL_ACCEPTED',
        details: 'Pinned Cashflow KPI',
      );

      final bundle = await ExecutiveGovernanceExportService.buildBundle(
        businessId: bizId,
        bossName: 'Director Musa',
        currencyCode: 'USD',
      );

      final decoded = jsonDecode(bundle.toJsonString()) as Map<String, dynamic>;
      expect(decoded['schemaVersion'], 'v3.66.0');
      expect(decoded['businessId'], bizId);
      expect(decoded['languageGovernance']['defaultLanguageCode'], 'sw');

      final csv = bundle.toCsvString();
      expect(csv, contains('"Sehemu","Kipimo","Value"'));
      expect(csv, contains('"SW"'));
      expect(csv, contains('"100.0%"'));

      final pdfBytes = await ExecutiveGovernanceExportService.buildPdfBytes(
        bundle,
      );
      expect(pdfBytes.length, greaterThan(400));
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });

    test('2. Syncs Boss language policy to local Hive store and hydrates across sessions', () async {
      const bizId = 'biz_phase96_sync';
      LanguageGovernancePolicyStore.setBusinessLanguagePolicy(
        businessId: bizId,
        defaultLanguage: SupportedLanguage.luganda,
        strictVerifiedOnly: true,
      );

      final syncRes =
          await ExecutiveGovernanceExportService.syncLanguagePolicyAcrossDevices(
            businessId: bizId,
            actorName: 'Boss Namukasa',
          );
      expect(syncRes.storageTarget, contains('Hive'));
      expect(syncRes.message, contains('LG'));

      LanguageGovernancePolicyStore.resetForTesting();
      expect(
        LanguageGovernancePolicyStore.defaultLanguageForBusiness(bizId),
        SupportedLanguage.english,
      );

      await ExecutiveGovernanceExportService.hydrateLocalPolicy(bizId);
      expect(
        LanguageGovernancePolicyStore.defaultLanguageForBusiness(bizId),
        SupportedLanguage.luganda,
      );
    });

    testWidgets(
      '3. BossLanguageAndScorecardConsole renders Export JSON, CSV, Board PDF & Sync Policy buttons',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: BossLanguageAndScorecardConsole(
                  businessId: 'biz_phase96_ui',
                  bossName: 'Boss Daniel',
                  currencyCode: 'UGX',
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('export_governance_json_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('export_governance_csv_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('export_governance_pdf_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('sync_language_policy_btn')),
          findsOneWidget,
        );

        final syncBtn = find.byKey(const ValueKey('sync_language_policy_btn'));
        final btnWidget = tester.widget<OutlinedButton>(syncBtn);
        await tester.runAsync(() async {
          btnWidget.onPressed!();
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.textContaining('Language policy (EN)'), findsOneWidget);
      },
    );
  });
}
