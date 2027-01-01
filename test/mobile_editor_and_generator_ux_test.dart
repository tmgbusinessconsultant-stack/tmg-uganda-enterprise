import 'package:tmg_app/features/ai_center/services/knowledge_base_service.dart';

import 'dart:io';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/presentation/widgets/document_editor_sheet.dart';
import 'package:tmg_app/features/ai_center/presentation/widgets/generator_tab.dart';
import 'package:tmg_app/features/ai_center/services/document_repository.dart';
import 'package:tmg_app/features/platform_v2/services/tmg_platform_v2_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('tmg_mobile_ux_');
    Hive.init(dir.path);
    await TmgPlatformV2Service.instance.ensureHydrated();
    await DocumentRepository.instance.ensureHydrated();
  });

  testWidgets(
    'Phone Viewport (360x800 + 300px Keyboard Open): AI Generator Filters, Prompt Generation & Compact Rich Editor Buttons',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final store = TmgStore()..enterDemoWorkspace(role: 'BOSS');
      final user = TmgUserContext.fromStore(store);
      bool createdCallbackFired = false;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: AiGeneratorTab(
                store: store,
                user: user,
                market: MarketConfig.globalConfig,
                onDocumentCreated: () => createdCallbackFired = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Test Category Filter Chip click ('Finance')
      await tester.tap(find.widgetWithText(ChoiceChip, 'Finance'));
      await tester.pumpAndSettle();
      expect(find.textContaining('GLOBAL TEMPLATE LIBRARY'), findsOneWidget);

      // Reset filter to 'ALL' and test Search Filter input
      await tester.tap(find.widgetWithText(ChoiceChip, 'ALL'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Contract');
      await tester.pumpAndSettle();
      expect(find.textContaining('Contract'), findsWidgets);

      // Clear search & scroll down to AI EXECUTIVE DOCUMENT GENERATORS section
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -550),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(ListTile).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).last);
      await tester.pumpAndSettle();

      // Enter client prompt & generate document
      await tester.enterText(
        find.byType(TextField).last,
        'Draft a comprehensive client service agreement for Q4',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate & Open in Rich Editor'));
      await tester.pumpAndSettle();

      expect(createdCallbackFired, isTrue);
      expect(tester.takeException(), isNull);

      // 2. Simulate Mobile On-Screen Keyboard Opening (viewInsets.bottom = 300) while editing
      final doc = KnowledgeBaseService.instance.searchDocuments(user).first;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            viewInsets: EdgeInsets.only(bottom: 300),
          ),
          child: MaterialApp(
            localizationsDelegates: const [FlutterQuillLocalizations.delegate],
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showEnterpriseDocumentSheet(
                      context: ctx,
                      user: user,
                      document: doc,
                      market: MarketConfig.globalConfig,
                      store: store,
                    ),
                    child: const Text('Open Mobile Sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Mobile Sheet'));
      await tester.pumpAndSettle();

      // Verify zero overflow with keyboard open & test compact Sign + Legal Hold buttons
      expect(tester.takeException(), isNull);
      expect(find.byType(QuillEditor), findsOneWidget);

      await tester.tap(find.text('Sign'));
      await tester.pumpAndSettle();
      expect(find.text('Signed'), findsOneWidget);

      await tester.tap(find.text('Legal Hold'));
      await tester.pumpAndSettle();
      expect(find.text('Legal Hold ON'), findsOneWidget);
    },
  );
}
