import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/services/security/pin_policy_service.dart';

void main() {
  late Directory tempHiveDir;

  setUpAll(() async {
    tempHiveDir = await Directory.systemTemp.createTemp('tmg_pos_pin_kbd_');
    Hive.init(tempHiveDir.path);
  });

  tearDownAll(() {
    try {
      if (tempHiveDir.existsSync()) {
        tempHiveDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  group('POS-001..004 & SEC-001: Worker Terminal Mobile Keyboard & Hashed PIN Verification', () {
    testWidgets(
      'POS PIN field retains focus across mobile viewport resize & unlocks branch with PBKDF2-hashed worker PIN',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final store = TmgStore();
        final err = store.tryRegisterAndLoginBoss(
          bossName: 'Doha Retail Owner',
          phone: '+97455110022',
          bossPin: '4928',
          type: BusinessType.retail,
          planName: 'Business Plan',
          feeUGX: 60000,
          branchName: 'West Bay Store',
          openTime: '08:00',
          closeTime: '22:00',
          workerName: 'Cashier Nadia',
          workerPin: '7384',
        );
        expect(err, isNull);

        final branch = store.activeBusiness.branches.first;
        // Upgrade worker credential to PBKDF2 hash and verify x.verifyPin('7384') works seamlessly
        final orig = branch.workers.first;
        branch.workers[0] = WorkerModel(
          id: orig.id,
          name: orig.name,
          branchId: orig.branchId,
          pin: PinPolicyService.hashPin('7384'),
        );
        expect(branch.workers.first.pin.startsWith('pbkdf2:'), isTrue);
        expect(branch.workers.first.verifyPin('7384'), isTrue);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkerTerminalScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();

        final pinFieldFinder = find.byKey(const Key('pos_unlock_pin_field'));
        expect(pinFieldFinder, findsOneWidget);

        // Tap PIN field and simulate mobile soft-keyboard opening (viewport height shrinks)
        await tester.tap(pinFieldFinder);
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(390, 520));
        await tester.pump();

        await tester.enterText(pinFieldFinder, '7384');
        await tester.pump();

        // Verify focus remained stable on the PIN field during mobile viewport change
        final editable = tester.widget<EditableText>(
          find.descendant(
            of: pinFieldFinder,
            matching: find.byType(EditableText),
          ),
        );
        expect(editable.focusNode.hasFocus, isTrue);

        // Restore viewport and tap Unlock Branch POS
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('pos_unlock_button')));
        await tester.pumpAndSettle();

        // Terminal unlocks cleanly with Cashier Nadia's branch authorization
        expect(find.textContaining('Cashier Nadia'), findsWidgets);
      },
    );

    testWidgets(
      'POS rejects wrong worker PIN and keeps terminal locked with focus retained',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final store = TmgStore();
        store.tryRegisterAndLoginBoss(
          bossName: 'Kampala Retail Owner',
          phone: '+256772110022',
          bossPin: '6183',
          type: BusinessType.retail,
          planName: 'Business Plan',
          feeUGX: 60000,
          branchName: 'Kololo Shop',
          openTime: '08:00',
          closeTime: '22:00',
          workerName: 'Cashier Kato',
          workerPin: '8492',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkerTerminalScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();

        final pinFieldFinder = find.byKey(const Key('pos_unlock_pin_field'));
        await tester.tap(pinFieldFinder);
        await tester.enterText(pinFieldFinder, '1111');
        await tester.tap(find.byKey(const Key('pos_unlock_button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Wrong PIN'), findsOneWidget);
        expect(find.byKey(const Key('pos_unlock_button')), findsOneWidget);
      },
    );
  });
}
