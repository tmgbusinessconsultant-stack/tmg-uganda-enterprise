import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/operations/business_operations_screen.dart';
import 'package:tmg_app/services/auth/supplier_auth_service.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_sup002_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('SUP-002 Unit & Negative: generateTemporaryPin uses secure randomness, addSupplier rejects invalid/weak PINs & never falls back to 482910', () {
    final store = TmgStore();

    final t1 = SupplierAuthService.generateTemporaryPin();
    final t2 = SupplierAuthService.generateTemporaryPin();
    expect(t1.length, 6);
    expect(t2.length, 6);
    expect(SupplierAuthService.validateNewPin(t1), isNull);
    expect(SupplierAuthService.validateNewPin(t2), isNull);

    // Invalid short PIN & weak sequential PIN must throw ArgumentError
    expect(
      () => store.addSupplier(name: 'Bad Pin Supplier', initialPin: '123'),
      throwsArgumentError,
    );
    expect(
      () => store.addSupplier(name: 'Weak Pin Supplier', initialPin: '123456'),
      throwsArgumentError,
    );

    // Omitted initialPin generates a random temporary PIN, never '482910'
    store.addSupplier(name: 'Auto Temp Supplier', phone: '+256700111222');
    final created = store.suppliers.last;
    expect(created.mustChangePin, isTrue);
    expect(created.pinHash, isNotEmpty);
    expect(created.pinSalt, isNotEmpty);

    final fallbackLogin = store.loginAsSupplier(
      phoneOrCode: created.supplierCode,
      plainPin: '482910',
    );
    expect(fallbackLogin.success, isFalse);
  });

  testWidgets(
    'SUP-002 Widget: masks PIN by default, supports show/hide toggle, rejects weak/empty PINs, and never displays PIN in success SnackBar',
    (tester) async {
      final store = TmgStore();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BusinessOperationsScreen(store: store, branchId: 'ALL'),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Add Supplier'));
      await tester.pumpAndSettle();

      // Verify PIN field is masked by default
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('add_supplier_pin_field')))
            .obscureText,
        isTrue,
      );

      // Boss can toggle visibility inside the dialog to read temporary PIN
      await tester.tap(find.byKey(const Key('toggle_supplier_pin_visibility')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('add_supplier_pin_field')))
            .obscureText,
        isFalse,
      );
      await tester.tap(find.byKey(const Key('toggle_supplier_pin_visibility')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('add_supplier_pin_field')))
            .obscureText,
        isTrue,
      );

      // Enter supplier name and clear PIN -> blocked with inline validation error
      await tester.enterText(
        find.widgetWithText(TextField, 'Supplier / Distributor Name *'),
        'Kampala Fresh Foods Ltd',
      );
      await tester.enterText(
        find.byKey(const Key('add_supplier_pin_field')),
        '',
      );
      await tester.tap(find.byKey(const Key('save_supplier_button')));
      await tester.pump();
      expect(
        find.text(
          'Enter a valid 6-digit numeric temporary PIN for the supplier.',
        ),
        findsOneWidget,
      );

      // Weak PIN '123456' -> blocked with weak PIN policy error
      await tester.enterText(
        find.byKey(const Key('add_supplier_pin_field')),
        '123456',
      );
      await tester.tap(find.byKey(const Key('save_supplier_button')));
      await tester.pump();
      expect(
        find.textContaining('Choose a stronger 6-digit PIN'),
        findsOneWidget,
      );

      // Enter strong 6-digit temporary PIN and save
      const secretTempPin = '739482';
      await tester.enterText(
        find.byKey(const Key('add_supplier_pin_field')),
        secretTempPin,
      );
      await tester.tap(find.byKey(const Key('save_supplier_button')));
      await tester.pumpAndSettle();

      // Verify SnackBar confirms creation WITHOUT leaking plaintext PIN or '482910'
      expect(find.textContaining(secretTempPin), findsNothing);
      expect(find.textContaining('482910'), findsNothing);
      expect(
        find.textContaining(
          'Supplier must change their temporary PIN on first login.',
        ),
        findsOneWidget,
      );

      // Verify supplier authenticates with secretTempPin and requires PIN change
      final created = store.suppliers.last;
      final authRes = store.loginAsSupplier(
        phoneOrCode: created.supplierCode,
        plainPin: secretTempPin,
      );
      expect(authRes.success, isTrue);
      expect(authRes.requiresPinChange, isTrue);
    },
  );
}
