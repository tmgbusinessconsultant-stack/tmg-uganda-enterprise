import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/power_bi_chart.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_pbi_sw_');
    Hive.init(dir.path);
  });

  testWidgets(
    'PowerBiSuite renders 8th Supply & Water BI tab with live Delivery & Water metrics',
    (tester) async {
      final store = TmgStore();
      store.enterDemoWorkspace(role: 'BOSS');
      store.seedWaterDemoSample(forceRefresh: true);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: PowerBiSuite(store: store)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Supply & Delivery'), findsOneWidget);
      await tester.ensureVisible(find.text('Supply & Delivery'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supply & Delivery'));
      await tester.pumpAndSettle();

      expect(find.text('B2B SUPPLIER & FLEET DELIVERY BI'), findsOneWidget);
      expect(find.text('WATER UTILITY & METERED BILLING BI'), findsOneWidget);
    },
  );
}
