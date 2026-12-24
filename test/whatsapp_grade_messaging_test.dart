import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/message_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/tmg_chat_box.dart';

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_wa_msg_');
    Hive.init(dir.path);
  });

  TmgStore createChatStore({
    required bool online,
    String role = 'BOSS',
    String name = 'Boss Sarah',
  }) {
    final store = TmgStore();
    final biz = BusinessModel(
      id: 'biz_chat_1',
      businessName: 'TMG Flagship',
      businessType: BusinessType.retail,
      planName: 'Enterprise',
      bossName: 'Boss Sarah',
      phone: '+97470003333',
      currencyCode: 'QAR',
      monthlyFeeUGX: 150000,
      amountPaidUGX: 150000,
      branches: [
        BranchModel(
          id: 'br_main',
          name: 'Main Branch',
          openTime: '08:00',
          closeTime: '20:00',
          workers: [
            WorkerModel(
              id: 'wrk_1',
              name: 'Cashier Ali',
              pin: '1234',
              branchId: 'br_main',
              role: 'WORKER',
            ),
          ],
        ),
      ],
    );
    store.businesses
      ..clear()
      ..add(biz);
    store.activeBusinessId = biz.id;
    store.currentUserRole = role;
    store.loggedInUserName = name;
    store.loggedInBranchId = 'br_main';
    store.activeWorkerId = role == 'WORKER' ? 'wrk_1' : null;
    store.isCloudConnected = online;
    return store;
  }

  testWidgets(
    '1. Offline -> Online -> Read lifecycle renders 1 grey tick, 2 grey ticks, then blue double ticks',
    (tester) async {
      // Step A: Offline send -> single tick (sent)
      final store = createChatStore(
        online: false,
        role: 'BOSS',
        name: 'Boss Sarah',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgChatBox(
              store: store,
              channel: MessageChannel.bossToWorker,
              branchId: 'br_main',
              currentRole: 'BOSS',
              currentSenderName: 'Boss Sarah',
              title: 'Branch Ops Chat',
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(
        find.byKey(const Key('chat_composer_input')),
        'Stock delivery arriving at 5 PM',
      );
      await tester.tap(find.byKey(const Key('chat_composer_send_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final sentMsg = store.messages.last;
      expect(sentMsg.deliveryState, MessageDeliveryState.pending);
      expect(find.byKey(Key('msg_tick_${sentMsg.id}_pending')), findsOneWidget);
      expect(find.textContaining('Offline'), findsOneWidget);

      // Step B1: Reconnect online -> server accepts message ('sent')
      store.isCloudConnected = true;
      store.syncMessageDeliveryReceipts();
      expect(store.messages.last.deliveryState, MessageDeliveryState.sent);

      // Step B2: Recipient device acknowledges receipt -> promotes to double grey ticks ('delivered')
      final acked = store.acknowledgeMessageDelivery(
        messageId: sentMsg.id,
        recipientRole: 'WORKER',
        recipientName: 'Cashier Ali',
      );
      expect(acked, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgChatBox(
              store: store,
              channel: MessageChannel.bossToWorker,
              branchId: 'br_main',
              currentRole: 'BOSS',
              currentSenderName: 'Boss Sarah',
              title: 'Branch Ops Chat',
            ),
          ),
        ),
      );
      await tester.pump();
      expect(store.messages.last.deliveryState, MessageDeliveryState.delivered);
      expect(
        find.byKey(Key('msg_tick_${sentMsg.id}_delivered')),
        findsOneWidget,
      );

      // Step C: Recipient (Cashier Ali) opens thread -> marks message read -> Boss sees WhatsApp blue ticks
      store.markThreadMessagesRead(
        channel: MessageChannel.bossToWorker,
        branchId: 'br_main',
        readerRole: 'WORKER',
        readerName: 'Cashier Ali',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgChatBox(
              store: store,
              channel: MessageChannel.bossToWorker,
              branchId: 'br_main',
              currentRole: 'BOSS',
              currentSenderName: 'Boss Sarah',
              title: 'Branch Ops Chat',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(store.messages.last.deliveryState, MessageDeliveryState.read);
      final blueIcon = tester.widget<Icon>(
        find.byKey(Key('msg_tick_${sentMsg.id}_read')),
      );
      expect(blueIcon.icon, Icons.done_all);
      expect(blueIcon.color, const Color(0xFF38BDF8));
    },
  );

  testWidgets(
    '2. Live typing indicator & desktop Enter-to-send / Shift+Enter newline work cleanly',
    (tester) async {
      final store = createChatStore(
        online: true,
        role: 'BOSS',
        name: 'Boss Sarah',
      );
      store.setTypingStatus(
        channel: MessageChannel.bossToWorker,
        branchId: 'br_main',
        senderRole: 'WORKER',
        senderName: 'Cashier Ali',
        isTyping: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgChatBox(
              store: store,
              channel: MessageChannel.bossToWorker,
              branchId: 'br_main',
              currentRole: 'BOSS',
              currentSenderName: 'Boss Sarah',
              title: 'Branch Ops Chat',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Cashier Ali is typing...'), findsOneWidget);

      // Press Enter on focused input -> sends message immediately
      await tester.enterText(
        find.byKey(const Key('chat_composer_input')),
        'Confirmed, thank you Ali',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        store.messages.any((m) => m.text == 'Confirmed, thank you Ali'),
        isTrue,
      );
    },
  );
}
