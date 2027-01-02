import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/communications/presentation/communications_hub_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/message_model.dart';
import 'package:tmg_app/services/messaging/messaging_attachment_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

TmgStore _seededStore({String? role, String? workerId}) {
  final store = TmgStore();
  final biz = BusinessModel(
    id: 'biz_hub_01',
    businessName: 'TMG Hub Enterprise',
    businessType: BusinessType.values.first,
    planName: 'Business',
    bossName: 'Sarah Owner',
    phone: '+256700000010',
    monthlyFeeUGX: 70000,
    amountPaidUGX: 70000,
    branches: [
      BranchModel(
        id: 'br_hq',
        name: 'Kampala HQ',
        openTime: '08:00',
        closeTime: '20:00',
        workers: [
          WorkerModel(
            id: 'w_cash_1',
            name: 'John Cashier',
            branchId: 'br_hq',
            pin: '1111',
            pinHash: 'h',
            pinSalt: 's',
            pinIterations: 1,
            pinAlgorithm: 'sha256',
            role: 'CASHIER',
          ),
        ],
      ),
      BranchModel(
        id: 'br_west',
        name: 'Entebbe Branch',
        openTime: '08:00',
        closeTime: '20:00',
        workers: const [],
      ),
    ],
  );
  store.businesses
    ..clear()
    ..add(biz);
  store.activeBusinessId = biz.id;
  store.currentUserRole = role;
  store.activeWorkerId = workerId;
  store.loggedInUserName = role == 'BOSS'
      ? 'Sarah Owner'
      : (workerId != null ? 'John Cashier' : '');
  store.loggedInBranchId = workerId != null ? 'br_hq' : null;
  return store;
}

void main() {
  test('Base64 expansion limit rejects >820KB encoded attachments', () {
    final oversizedBase64 = 'A' * (830 * 1024);
    final res = MessagingAttachmentService.validateAttachment(
      type: ChatAttachmentType.image,
      fileName: 'receipt.png',
      base64Payload: oversizedBase64,
    );
    expect(res.isValid, isFalse);
    expect(res.error, contains('820KB'));
  });

  testWidgets(
    'Unauthenticated session sees Verified Session Required lock screen (never BOSS)',
    (tester) async {
      final store = _seededStore(role: null, workerId: null);
      await tester.pumpWidget(
        MaterialApp(home: CommunicationsHubScreen(store: store)),
      );
      expect(find.text('Verified Session Required'), findsOneWidget);
      expect(find.text('Executive & Support'), findsNothing);
    },
  );

  testWidgets(
    'Cashier sees only authorized branch and cannot see Executive & Support channel',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _seededStore(role: 'WORKER', workerId: 'w_cash_1');
      await tester.pumpWidget(
        MaterialApp(home: CommunicationsHubScreen(store: store)),
      );
      expect(find.text('Team & Branch Chat'), findsOneWidget);
      expect(find.text('Executive & Support'), findsNothing);
      expect(find.text('Kampala HQ'), findsOneWidget);
      expect(find.text('Entebbe Branch'), findsNothing);
    },
  );

  testWidgets(
    'Owner on Desktop sees 3-pane layout including Executive & Support and Context Panel',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _seededStore(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(home: CommunicationsHubScreen(store: store)),
      );
      expect(find.text('Executive & Support'), findsOneWidget);
      expect(find.text('WORKSPACE CONTEXT'), findsOneWidget);
      expect(find.text('Entebbe Branch'), findsOneWidget);
    },
  );

  testWidgets(
    'Mobile viewport renders compact Team Chat selector without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _seededStore(role: 'BOSS');
      await tester.pumpWidget(
        MaterialApp(home: CommunicationsHubScreen(store: store)),
      );
      expect(find.text('Team Chat'), findsOneWidget);
      expect(find.text('WORKSPACE CONTEXT'), findsNothing);
    },
  );
}
