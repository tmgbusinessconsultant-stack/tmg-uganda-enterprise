import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/tmg_ai_copilot_sheet.dart';

TmgStore _copilotWidgetStore({String? role}) {
  final store = TmgStore();
  final biz = BusinessModel(
    id: 'biz_ui_01',
    businessName: 'TMG Enterprise Flagship',
    businessType: BusinessType.values.first,
    planName: 'Enterprise',
    bossName: 'Executive Owner',
    phone: '+256700000022',
    monthlyFeeUGX: 150000,
    amountPaidUGX: 150000,
    branches: [
      BranchModel(
        id: 'br_1',
        name: 'Kampala HQ',
        openTime: '08:00',
        closeTime: '22:00',
        workers: const [],
      ),
    ],
  );
  store.businesses
    ..clear()
    ..add(biz);
  store.activeBusinessId = biz.id;
  store.currentUserRole = role;
  store.loggedInUserName = role == 'BOSS' ? 'Executive Owner' : 'Staff User';
  return store;
}

void main() {
  testWidgets(
    '1. Unauthenticated user sees GUEST role (never BOSS) and cannot see Executive Briefing',
    (tester) async {
      final store = _copilotWidgetStore(role: null);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TmgAiCopilotSheet(store: store)),
        ),
      );
      expect(find.text('TMG COPILOT V3 (GUEST)'), findsOneWidget);
      expect(find.text('Executive Briefing'), findsNothing);
    },
  );

  testWidgets(
    '2. Owner asking Business Intelligence gets structured KPI cards & Verified Source citation',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _copilotWidgetStore(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgAiCopilotSheet(
              store: store,
              initialPrompt: 'How is my business performing this month?',
              replyProvider:
                  ({
                    required store,
                    required question,
                    required history,
                  }) async {
                    return const AiCoPilotReply(
                      text: 'Business performance analysis completed.',
                      isLiveOnline: false,
                    );
                  },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Business Performance Overview'),
        findsOneWidget,
      );
      expect(find.text('Completed Receipts'), findsOneWidget);
      expect(find.textContaining('Verified Source:'), findsOneWidget);
      expect(find.text('TMG Copilot is analyzing...'), findsNothing);
    },
  );

  testWidgets(
    '3. Worker asking Financial Analysis gets Restricted access warning instead of profit figures',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _copilotWidgetStore(role: 'WORKER');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgAiCopilotSheet(
              store: store,
              initialPrompt: 'Why did my profit decrease?',
              replyProvider:
                  ({
                    required store,
                    required question,
                    required history,
                  }) async {
                    return const AiCoPilotReply(
                      text: 'Profit analysis generated.',
                      isLiveOnline: false,
                    );
                  },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Restricted Financial & Business Intelligence'),
        findsOneWidget,
      );
      expect(find.text('Completed Receipts'), findsNothing);
    },
  );

  testWidgets(
    '4. AI request failure clears loading indicator and displays safe fallback error',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _copilotWidgetStore(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgAiCopilotSheet(
              store: store,
              initialPrompt: 'How is my business performing this month?',
              replyProvider:
                  ({
                    required store,
                    required question,
                    required history,
                  }) async {
                    throw Exception('Simulated network outage');
                  },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'TMG Copilot could not complete your request. Please try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('TMG Copilot is analyzing...'), findsNothing);
    },
  );
}
