import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/admin/admin_panel_screen.dart';
import 'package:tmg_app/features/ecosystem/tmg_ecosystem_hub_screen.dart';
import 'package:tmg_app/models/service_request_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_v2_step3_');
    Hive.init(dir.path);
  });
  testWidgets(
    'De-cluttered Tools Library defaults to Most Used (6) cards & expands to All Tools (11)',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pumpWidget(
        MaterialApp(
          home: TmgEcosystemHubScreen(
            initialSection: 'tools',
            marketConfig: MarketConfig.globalConfig,
            onBackToGate: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Most Used (6)'), findsOneWidget);
      expect(find.text('MOST USED QUICK-LAUNCH TOOLS (TOP 6)'), findsOneWidget);
      expect(find.text('Launch AI Generator'), findsNWidgets(6));
      await tester.tap(find.text('All Tools (11)'));
      await tester.pumpAndSettle();
      expect(find.text('Launch AI Generator'), findsNWidgets(11));
      await tester.binding.setSurfaceSize(null);
    },
  );
  testWidgets(
    'Admin Service Requests Pipeline tab displays client orders & advances across 6 states',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      final store = TmgStore()
        ..currentUserRole = 'ADMIN'
        ..loggedInUserName = 'TMG Super Admin';
      store.submitServiceRequest(
        serviceCategory: 'Branding',
        serviceTitle: 'Complete Brand Identity & Profile Design',
        clientName: 'Doha Ventures',
        clientPhone: '+97455001122',
        businessDetails: 'Logo, brand book and pitch deck',
        currencyCode: 'QAR',
        estimatedQuote: 345,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TmgAdminPanelScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();
      final navFinder = find.text('Support & Services');
      if (navFinder.evaluate().isNotEmpty) {
        await tester.ensureVisible(navFinder);
        await tester.tap(navFinder);
        await tester.pump(const Duration(milliseconds: 300));
      }
      final servicesTab = find.text('Services (1)');
      if (servicesTab.evaluate().isNotEmpty) {
        await tester.ensureVisible(servicesTab);
        await tester.tap(servicesTab);
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.ensureVisible(find.text('Services (1)'));
      await tester.tap(find.text('Services (1)'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('PROFESSIONAL SERVICE REQUESTS PIPELINE (1)'),
        findsOneWidget,
      );
      expect(find.textContaining('Doha Ventures'), findsOneWidget);
      await tester.tap(find.text('In Progress'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        store.serviceRequests.first.status,
        ServiceRequestStatus.inProgress,
      );
      await tester.binding.setSurfaceSize(null);
    },
  );
}
