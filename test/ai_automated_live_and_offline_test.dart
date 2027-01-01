import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TmgLiveAiService.forceOfflineMode = true;
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_ai_auto_verify_');
    Hive.init(dir.path);
  });

  test('1. Offline AI Coach answers all 12 BusinessTypes accurately for BOSS & WORKER', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    store.geminiApiKey = '';

    for (final sector in BusinessType.values) {
      final b = store.activeBusiness;
      store.businesses[0] = BusinessModel(
        id: b.id,
        bossName: b.bossName,
        phone: b.phone,
        bossPin: b.bossPin,
        businessType: sector,
        planName: b.planName,
        monthlyFeeUGX: b.monthlyFeeUGX,
        amountPaidUGX: b.amountPaidUGX,
        branches: b.branches,
      );

      store.currentUserRole = 'BOSS';
      final bossReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'Analyze my profit margin and sector guide',
      );
      expect(bossReply.isLiveOnline, isFalse);
      expect(
        bossReply.text.trim().length,
        greaterThan(50),
        reason: 'BOSS reply empty for $sector',
      );

      store.currentUserRole = 'WORKER';
      final workerReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'How do I scan barcode and print receipt?',
      );
      expect(
        workerReply.text.contains('WORKER POS'),
        isTrue,
        reason: 'WORKER POS guide missing for $sector',
      );
      expect(
        workerReply.text.contains('True Net Profit'),
        isFalse,
        reason: 'Profit leaked to WORKER in $sector',
      );
    }
  });

  test(
    '2. Strict RBAC Data Isolation across WORKER, SUPERVISOR, SUPPLIER & ADMIN',
    () async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.geminiApiKey = '';

      // WORKER cannot see net profit or COGS
      store.currentUserRole = 'WORKER';
      final wReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'What is the net profit margin and wholesale COGS?',
      );
      expect(wReply.text.contains('True Net Profit'), isFalse);
      expect(wReply.text.contains('COGS'), isFalse);

      // SUPERVISOR gets goods movement & low stock alerts, zero net profit
      store.currentUserRole = 'SUPERVISOR';
      final supvReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'Which goods have the fastest movement rate?',
      );
      expect(supvReply.text.contains('GOODS MOVEMENT & TURNOVER RATE'), isTrue);
      expect(supvReply.text.contains('True Net Profit'), isFalse);

      // SUPPLIER gets portal guide only
      store.currentUserRole = 'SUPPLIER';
      final suppReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'How do I confirm purchase orders?',
      );
      expect(suppReply.text.contains('SUPPLIER PORTAL'), isTrue);
      expect(suppReply.text.contains('True Net Profit'), isFalse);

      // ADMIN gets fleet summary
      store.currentUserRole = 'ADMIN';
      final adminReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'Show platform fleet summary',
      );
      expect(adminReply.text.contains('TMG PLATFORM FLEET SUMMARY'), isTrue);
    },
  );

  test('3. Invalid API Key gracefully falls back to Offline Sector Coach with diagnostic note', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    store.currentUserRole = 'BOSS';
    store.geminiApiKey = 'AIzaSy_INVALID_TEST_KEY_00000';

    final reply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'How do I use Power BI and export reports?',
    );
    expect(reply.isLiveOnline, isFalse);
    expect(reply.text.contains('[Offline Sector Coach Active]'), isTrue);
    expect(reply.diagnosticNote, isNotNull);
  });

  test('4. Live Gemini 2.5 Flash E2E Probe (runs automatically when GEMINI_API_KEY env var is set)', () async {
    await Future.delayed(const Duration(milliseconds: 1600));
    final liveKey = Platform.environment['GEMINI_API_KEY']?.trim() ?? '';
    if (liveKey.isEmpty) {
      markTestSkipped(
        'Set GEMINI_API_KEY in PowerShell to run live Gemini 2.5 network check.',
      );
      return;
    }

    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    store.currentUserRole = 'BOSS';
    store.geminiApiKey = liveKey;

    final reply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'Give me 3 concise actions to increase retail repeat customers in Kampala and Doha.',
    );
    expect(
      reply.isLiveOnline,
      isTrue,
      reason: 'Live Gemini failed: ${reply.diagnosticNote}',
    );
    expect(reply.text.trim().length, greaterThan(60));
  });
}
