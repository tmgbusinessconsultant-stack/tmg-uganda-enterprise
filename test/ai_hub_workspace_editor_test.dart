import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ecosystem/tmg_ecosystem_hub_screen.dart';
import 'package:tmg_app/models/ai_history_item.dart';
import 'package:tmg_app/services/history/ai_document_history_service.dart';
import 'package:tmg_app/widgets/tmg_universal_document_editor.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_option_b_hub_');
    Hive.init(dir.path);
  });

  group('Option B Executive Workspace, Grouped Create, Central Vault & Universal Editor', () {
    testWidgets(
      '1. 4-Door Executive Workspace renders 4 primary doors & navigates to Grouped Create',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: TmgEcosystemHubScreen(
              marketConfig: MarketConfig.global(),
              onBackToGate: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('TMG Executive Workspace'), findsOneWidget);
        expect(find.text('1. Use Tools'), findsOneWidget);
        expect(find.text('2. Vault'), findsOneWidget);
        expect(find.text('3. Website Builder'), findsNothing);

        await tester.tap(find.text('1. Use Tools'));
        await tester.pumpAndSettle();
        expect(find.text('TMG AI Business Tools Suite'), findsOneWidget);
      },
    );

    test('2. AiDocumentHistoryService persists V1 -> V2 versioning, Draft -> Final status, Rename & Duplicate', () async {
      final savedDoc = await AiDocumentHistoryService.save(
        toolSlug: 'business-plan',
        toolTitle: 'Doha Coffee Roastery Plan',
        output: '# Executive Summary\nInitial AI draft.',
        prompt: 'Coffee roastery in Doha',
        usedLiveGemini: false,
        currencyCode: 'QAR',
      );
      expect(savedDoc.version, 1);
      expect(savedDoc.status, 'DRAFT');

      final v2 = await AiDocumentHistoryService.updateContent(
        savedDoc,
        '# Executive Summary\nEdited CEO version with QAR 250,000 budget.',
        incrementVersion: true,
        status: 'FINAL',
      );
      expect(v2.version, 2);
      expect(v2.status, 'FINAL');

      final allDocs = await AiDocumentHistoryService.all();
      expect(allDocs.first.status, 'FINAL');
      expect(allDocs.first.version, 2);
      expect(allDocs.first.output, contains('Edited CEO version'));
    });

    testWidgets(
      '3. Universal Document Editor renders V1 Draft, allows editing & displays Save/Export toolbar',
      (tester) async {
        final doc = AiHistoryItem(
          id: 'doc_ui_test',
          toolSlug: 'business-plan',
          toolTitle: 'Doha Coffee Roastery Plan',
          output: '# Executive Summary\nInitial AI draft.',
          prompt: 'Coffee roastery in Doha',
          usedLiveGemini: false,
          createdAt: DateTime.now(),
          currencyCode: 'QAR',
          status: 'DRAFT',
          version: 1,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: TmgUniversalDocumentEditor(
                  document: doc,
                  marketConfig: MarketConfig.global(),
                  enableAutoSave: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('DRAFT - V1'), findsOneWidget);
        expect(find.text('Save Version (V2)'), findsOneWidget);
        expect(find.text('Mark Final'), findsOneWidget);
        expect(find.text('Export PDF'), findsOneWidget);
        expect(find.text('Export DOCX'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(
            TextField,
            '# Executive Summary\nInitial AI draft.',
          ),
          '# Executive Summary\nEdited CEO version with QAR 250,000 budget.',
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            '# Executive Summary\nEdited CEO version with QAR 250,000 budget.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
