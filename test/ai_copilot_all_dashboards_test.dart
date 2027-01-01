import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_ai_copilot_sectors_');
    Hive.init(dir.path);
  });

  test('AI Co-Pilot answers sector-specific questions accurately across all BusinessTypes and isolates Supplier from Owner financials', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');

    // Verify every BusinessType receives a tailored sector guide without errors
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
        question:
            'Give me the sector guide and how to use features for my business',
      );
      expect(
        bossReply.text.trim().length,
        greaterThan(40),
        reason: 'Empty BOSS reply for $sector',
      );
      expect(bossReply.text.contains('\u2022'), isFalse);

      store.currentUserRole = 'WORKER';
      final workerReply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: 'Give me the worker sector guide for POS',
      );
      expect(
        workerReply.text.trim().length,
        greaterThan(40),
        reason: 'Empty WORKER reply for $sector',
      );
    }

    // Verify SUPPLIER never receives Owner financial figures
    store.currentUserRole = 'SUPPLIER';
    final supReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'What is the owner profit margin and how do I confirm delivery orders?',
    );
    expect(supReply.text.contains('SUPPLIER PORTAL'), isTrue);
    expect(supReply.text.contains('True Net Profit'), isFalse);

    // Verify ADMIN receives HQ fleet overview
    store.currentUserRole = 'ADMIN';
    final adminReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'Show platform fleet summary',
    );
    expect(adminReply.text.contains('TMG PLATFORM FLEET SUMMARY'), isTrue);
  });

  test('Supervisor AI Co-Pilot reports goods movement rates & stock alerts while hiding Owner net profit and wholesale costs', () async {
    final store = TmgStore();
    store.enterDemoWorkspace(role: 'BOSS');
    store.currentUserRole = 'SUPERVISOR';
    store.loggedInUserName = 'Grace Supervisor';

    final rateReply = await TmgLiveAiService.askCoPilot(
      store: store,
      question: 'What is the movement rate of goods and fast-moving stock?',
    );
    expect(rateReply.text.contains('GOODS MOVEMENT & TURNOVER RATE'), isTrue);
    expect(rateReply.text.contains('True Net Profit'), isFalse);
    expect(rateReply.text.contains('COGS'), isFalse);
  });
}
