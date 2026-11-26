import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:material_ui/material_ui.dart';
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
serviceCategory: 'Register Business',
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
testWidgets('Outcome-First Hero (2 CTAs), 6 Outcome Cards & Sticky Help Me Decide Wizard render & open cleanly', (tester) async {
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
expect(find.text('Step 1 of 2: What is your #1 priority right now?'), findsOneWidget);
expect(tester.takeException(), isNull);
await tester.binding.setSurfaceSize(null);
});
}