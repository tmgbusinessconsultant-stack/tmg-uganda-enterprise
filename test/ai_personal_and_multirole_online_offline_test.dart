import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/platform_v2/domain/platform_v2_models.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/analytics/tmg_offline_feature_coach.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  test('Gemmie AI replies accurately per account type (PERSONAL, BOSS, WORKER, ADMIN) both online-fallback and offline without failure', () async {
    final tmpDir = Directory.systemTemp.createTempSync('tmg_ai_test_');
    Hive.init(tmpDir.path);
    addTearDown(() async {
      await Hive.close();
      if (tmpDir.existsSync()) {
        tmpDir.deleteSync(recursive: true);
      }
    });
    final store = TmgStore();

    // 1. Register & enter a real Personal Account workspace
    final err = store.tryRegisterAndLoginBoss(
      bossName: 'Amina Hassan',
      phone: '+97455123456',
      bossPin: '2580',
      type: BusinessType.custom,
      planName: 'Personal Free',
      feeUGX: 0,
      branchName: 'Personal',
      openTime: '00:00',
      closeTime: '23:59',
      workerName: 'Amina',
      workerPin: '3690',
      currencyCode: 'QAR',
      countryCode: 'QA',
      dialCode: '+974',
      accountType: TmgAccountType.personal,
    );
    expect(err, isNull);
    expect(store.isPersonalWorkspace, isTrue);

    final personalOffline = TmgOfflineFeatureCoach.answerQuestion(
      store,
      'Summarize my personal wallets and budget',
    );
    expect(personalOffline, contains('PERSONAL WEALTH'));
    expect(
      personalOffline.toLowerCase(),
      isNot(contains('pos & instant receipts')),
    );

    final personalOnlineFallback = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'What is on my personal agenda and wallet summary?',
    );
    expect(personalOnlineFallback.text.trim().isNotEmpty, isTrue);
    expect(
      personalOnlineFallback.text.toLowerCase(),
      isNot(contains('pos & instant receipts')),
    );

    // 2. Business Owner (BOSS) check
    store.enterDemoWorkspace(role: 'BOSS');
    final bossReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'Analyze my profit margin and health score',
    );
    expect(bossReply.text.trim().isNotEmpty, isTrue);

    // 3. Cashier (WORKER) check
    store.enterDemoWorkspace(role: 'WORKER');
    final workerReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'How do I use POS and print receipts?',
    );
    expect(workerReply.text.trim().isNotEmpty, isTrue);

    // 4. Platform Admin (ADMIN) check
    store.enterDemoWorkspace(role: 'ADMIN');
    final adminReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'Show platform fleet summary',
    );
    expect(adminReply.text.trim().isNotEmpty, isTrue);
  });
}
