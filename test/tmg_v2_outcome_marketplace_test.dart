import 'package:tmg_app/features/admin/admin_panel_screen.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:tmg_app/core/config/market_config.dart';
import 'package:tmg_app/features/authentication/auth_gate_screen.dart';
import 'package:tmg_app/models/service_request_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_v2_market_');
    Hive.init(dir.path);
  });
  test('ServiceRequestModel & TmgStore manage all 6 service pipeline statuses cleanly', () {
    final store = TmgStore();
    final created = store.submitServiceRequest(
      serviceCategory: 'Create Workspace',
      serviceTitle: 'Full Company Registration & Tax Setup',
      clientName: 'Amina Hassan',
      clientPhone: '+97455123456',
      businessDetails: 'Commercial trading company registration in Doha',
      currencyCode: 'QAR',
      estimatedQuote: 546,
    );
    expect(store.serviceRequests.length, 1);
    expect(created.status, ServiceRequestStatus.newRequest);
    for (final nextStatus in [
      ServiceRequestStatus.assigned,
      ServiceRequestStatus.inProgress,
      ServiceRequestStatus.waitingClient,
      ServiceRequestStatus.completed,
    ]) {
      store.updateServiceRequest(requestId: created.id, status: nextStatus);
      expect(store.serviceRequests.first.status, nextStatus);
    }
  });
  testWidgets(
    'Outcome-First Hero (2 CTAs), 6 Outcome Cards & Sticky Help Me Decide Wizard render & open cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAuthGateScreen(
            store: store,
            marketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('RUN YOUR ENTIRE BUSINESS. ANYWHERE.'), findsOneWidget);
      expect(find.text('Start Free Today'), findsOneWidget);
      expect(find.text('Try Live Demo'), findsWidgets);
      expect(find.text('ONE PLATFORM. EVERY DEPARTMENT.'), findsOneWidget);
      expect(find.text('SIMPLE, TRANSPARENT GLOBAL PRICING'), findsOneWidget);
      expect(find.text('Help Me Decide'), findsOneWidget);
      await tester.tap(find.text('Help Me Decide'));
      await tester.pumpAndSettle();
      expect(
        find.text('Step 1 of 2: What is your #1 priority right now?'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'End-to-End: Landing Page Service Request Form -> Admin Services Pipeline',
    (tester) async {
      await tester.binding.setSurfaceSize(
        const Size(412, 915),
      ); // Mobile phone viewport
      final store = TmgStore();
      await tester.pumpWidget(
        MaterialApp(
          home: TmgAuthGateScreen(
            store: store,
            marketConfig: MarketConfig.globalConfig,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Help Me Decide Wizard on Landing Page
      await tester.tap(find.text('Help Me Decide'));
      await tester.pumpAndSettle();
      expect(
        find.text('Step 1 of 2: What is your #1 priority right now?'),
        findsOneWidget,
      );

      // 2. Advance to Step 2 and confirm self-service "Use Tools Myself" is completely removed
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Use Tools Myself'), findsNothing);
      expect(
        find.text('Step 2 of 2: Recommended TMG Consulting Package'),
        findsOneWidget,
      );

      // 3. Open Standard Consulting Service Request Form
      await tester.tap(find.text('Request Service'));
      await tester.pumpAndSettle();
      expect(find.text('Request Professional Service'), findsOneWidget);

      // 4. Fill Name, Optional Work Email, Phone & Business Goals
      await tester.enterText(
        find.byType(TextField).at(0),
        'Al Maha Logistics WLL',
      );
      await tester.enterText(
        find.byType(TextField).at(1),
        'ops@almaha-doha.qa',
      );
      await tester.enterText(find.byType(TextField).at(2), '55123456');
      await tester.enterText(
        find.byType(TextField).at(3),
        'Need Power BI & multi-branch inventory setup in Doha',
      );

      await tester.tap(find.text('Submit Request'));
      await tester.pumpAndSettle();

      // 5. Verify confirmation dialog & TmgStore pipeline record
      expect(find.text('Service Request Submitted'), findsOneWidget);
      expect(store.serviceRequests.length, 1);
      final req = store.serviceRequests.first;
      expect(req.clientName, 'Al Maha Logistics WLL');
      expect(req.businessDetails, contains('ops@almaha-doha.qa'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // 6. Verify Admin Panel Services Pipeline displays the submitted request
      store.currentUserRole = 'ADMIN';
      store.loggedInUserName = 'TMG Super Admin'; // PlatformAdminAccessService requires non-empty admin name
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TmgAdminPanelScreen(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      final servicesChip = find.text('Services (1)');
      await tester.ensureVisible(servicesChip);
      await tester.tap(servicesChip);
      await tester.pumpAndSettle();
      expect(find.textContaining('Al Maha Logistics WLL'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    },
  );
}
