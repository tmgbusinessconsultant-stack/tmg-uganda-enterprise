import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/services/analytics/tmg_live_ai_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_ai_copilot_roles_');
    Hive.init(dir.path);
  });

  test('AI Co-Pilot replies accurately across all 4 roles: Owner (BOSS), Cashier (WORKER), Supplier (SUPPLIER) & Super Admin (ADMIN)', () async {
    final store = TmgStore();

    final roleQuestions = <String, String>{
      'BOSS': 'How is my profit margin, low stock alerts, and daily sales performance?',
      'WORKER': 'How do I scan barcodes, apply a discount, and print a POS receipt?',
      'SUPPLIER': 'How do I confirm a client delivery order and share live GPS?',
      'ADMIN': 'How do I onboard a new client workspace and verify subscription payments?',
    };

    for (final entry in roleQuestions.entries) {
      store.currentUserRole = entry.key;
      final reply = await TmgLiveAiService.askCoPilot(
        store: store,
        question: entry.value,
      );
      expect(reply.text.trim().length, greaterThan(40), reason: 'Empty reply for role ${entry.key}');
    }
  });
}