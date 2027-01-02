import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/services/analytics/ai_workspace_memory_engine.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  TmgLiveAiService.forceOfflineMode = true;
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('tmg_p139_ai_');
    Hive.init(dir.path);
  });
  test('Phase 139 (AI Learning & Role/Sector Precision): Adapts from client work, enforces RBAC & formats structured replies', () async {
    expect(AiModels.primary, startsWith('gemini-'));
    expect(AiModels.fallback, startsWith('gemini-'));
    final store = TmgStore();
    final regErr = store.tryRegisterAndLoginBoss(
      bossName: 'Doha Care Pharmacy',
      phone: '+256771998877',
      bossPin: '4829',
      type: BusinessType.pharmacy,
      planName: 'Business',
      feeUGX: 70300,
      branchName: 'Main Pharmacy',
      workerName: 'Amina',
      workerPin: '7391',
      openTime: '08:00',
      closeTime: '22:00',
    );
    expect(regErr, isNull);
    store.geminiApiKey =
        ''; // Exercise deterministic structured offline coach + learning memory
    // 1. Ask two domain questions so AiWorkspaceMemoryEngine learns client focus areas
    final reply1 = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'Analyze my profit margin and expiring pharmacy inventory',
    );
    expect(reply1.text, contains('Situation & Executive Summary'));
    expect(
      reply1.text,
      anyOf(
        contains('Evidence & Industry Benchmark'),
        contains('Evidence & Live Workspace Grounding'),
      ),
    );
    expect(reply1.text, contains('Pharmacy & Healthcare Playbook'));
    expect(reply1.text, contains('Expected Outcome & Compliance Guardrail'));
    await AiWorkspaceMemoryEngine.recordFeedback(
      businessId: store.activeBusinessId,
      role: 'BOSS',
      helpful: true,
      customPreferenceNote:
          'Always highlight FEFO batch expiry before reordering.',
    );
    final reply2 = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'What inventory actions should I take today?',
    );
    expect(reply2.text, contains('Learned Client Profile'));
    expect(reply2.text, contains('FEFO batch expiry'));
    // 2. Verify WORKER role strictly hides profit margins & enforces Cashier guardrail
    store.currentUserRole = 'WORKER';
    final workerReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'How do I scan barcode and print receipt?',
    );
    expect(workerReply.text, contains('Branch-scoped POS operations only'));
    expect(workerReply.text.toLowerCase(), isNot(contains('gross margin')));
    expect(workerReply.text.toLowerCase(), isNot(contains('industry median')));
    expect(workerReply.text.toLowerCase(), isNot(contains('tone=')));
    expect(workerReply.text.toLowerCase(), isNot(contains('true net profit')));
  });
}
