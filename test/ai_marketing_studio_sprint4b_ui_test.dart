import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/ai_center/domain/document_permissions.dart';
import 'package:tmg_app/features/ai_center/presentation/tmg_ai_center_screen.dart';
import 'package:tmg_app/features/ai_marketing_studio/data/repositories/marketing_repository.dart';
import 'package:tmg_app/services/security/enterprise_rbac_engine.dart';
import 'package:tmg_app/features/ai_marketing_studio/adapters/enterprise_marketing_workspace_adapter.dart';
import 'package:tmg_app/features/ai_marketing_studio/presentation/widgets/marketing_studio_tab.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_mkt_s4b_');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('tmg_marketing_studio_v1');
    await Hive.openBox<String>('tmg_platform_v2_state_v1');
  });

  tearDownAll(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('Sprint 4B: Marketing Studio Responsive UI & End-to-End Widget Workflow', () {
    testWidgets(
      'Renders without overflow on Mobile (375x812), Tablet (768x1024), and Desktop (1440x900)',
      (tester) async {
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.currentUserRole = 'BOSS';
        final repo = MarketingRepository(
          enableCloudSync: false,
          actorResolver: (bizId) async => VerifiedMarketingActor(
            uid: 'uid_boss_01',
            businessId: bizId,
            role: EnterpriseRole.bossOwner,
          ),
        );
        final user = TmgUserContext.fromStore(store);

        for (final size in <Size>[
          const Size(375, 812),
          const Size(768, 1024),
          const Size(1440, 900),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: MarketingStudioTab(
                    workspace: EnterpriseMarketingWorkspaceAdapter(
                      store: store,
                      user: user,
                    ),
                    market: MarketConfig.globalConfig,
                    repositoryOverride: repo,
                    forceOfflineMode: true,
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.textContaining('TMG AI MARKETING STUDIO'),
            findsOneWidget,
          );
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'Merchant generates grounded campaign, edits headline, saves edits, and approves campaign',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 1400));
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.currentUserRole = 'BOSS';
        store.allCatalogItems.add(
          CatalogItemModel(
            id: 'itm_promo_1',
            businessId: store.activeBusiness.id,
            branchId: 'br_1',
            name: 'Premium Karakoram Tea',
            sellingPriceUGX: 35,
            currencyCode: 'QAR',
          ),
        );

        final repo = MarketingRepository(
          enableCloudSync: false,
          actorResolver: (bizId) async => VerifiedMarketingActor(
            uid: 'uid_boss_01',
            businessId: bizId,
            role: EnterpriseRole.bossOwner,
          ),
        );
        final user = TmgUserContext.fromStore(store);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MarketingStudioTab(
                  workspace: EnterpriseMarketingWorkspaceAdapter(
                    store: store,
                    user: user,
                  ),
                  market: MarketConfig.globalConfig,
                  repositoryOverride: repo,
                  forceOfflineMode: true,
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();

        final generateBtn = find.byKey(const Key('marketing_generate_button'));
        expect(generateBtn, findsOneWidget);
        await tester.ensureVisible(generateBtn);
        await tester.pumpAndSettle();
        await tester.tap(generateBtn);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('marketing_campaign_preview')),
          findsOneWidget,
        );
        expect(find.text('NEEDSREVIEW'), findsOneWidget);

        // Edit headline and save edits
        final headlineField = find.byKey(const Key('marketing_headline_field'));
        await tester.ensureVisible(headlineField);
        await tester.enterText(headlineField, 'Signature Tea by TMG Merchant');
        final saveEditsBtn = find.byKey(
          const Key('marketing_save_edits_button'),
        );
        await tester.ensureVisible(saveEditsBtn);
        await tester.tap(saveEditsBtn);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        // Approve campaign
        final approveBtn = find.byKey(const Key('marketing_approve_button'));
        await tester.ensureVisible(approveBtn);
        await tester.tap(approveBtn);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(find.text('APPROVED'), findsOneWidget);
        expect(
          find.textContaining('3. SAVED CAMPAIGN LIBRARY'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'TmgAiCenterScreen exposes Marketing Studio chip for authorized creators',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        final store = TmgStore();
        store.enterDemoWorkspace(role: 'BOSS');
        store.currentUserRole = 'BOSS';

        await tester.pumpWidget(
          MaterialApp(home: TmgAiCenterScreen(store: store)),
        );
        await tester.pumpAndSettle();

        final chip = find.text('Marketing Studio');
        expect(chip, findsOneWidget);
        await tester.tap(chip);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('TMG AI MARKETING STUDIO'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
