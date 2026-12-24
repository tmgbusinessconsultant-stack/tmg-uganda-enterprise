import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/features/inventory/catalog_inventory_screen.dart';
import 'package:tmg_app/features/retail/pos_receipts_customers_sheet.dart';
import 'package:tmg_app/features/unified_agenda/presentation/unified_agenda_sheet.dart';
import 'package:tmg_app/features/water/water_billing_screen.dart';
import 'package:tmg_app/features/water/water_customer_registration_screen.dart';
import 'package:tmg_app/models/water_customer_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

Widget _scaledApp({required double textScale, required Widget home}) {
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  );
}

void main() {
  setUpAll(() async {
    await Hive.close();
    final dir = Directory.systemTemp.createTempSync('tmg_p0_mob_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  for (final width in <double>[320.0, 360.0]) {
    for (final textScale in <double>[1.0, 1.5, 2.0]) {
      testWidgets(
        'P0-MOB-03 & P0-MOB-04: WaterBillingScreen renders cleanly with zero overflow at ${width.toInt()}px and ${(textScale * 100).toInt()}% text scale',
        (tester) async {
          tester.view.physicalSize = Size(width, 760);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final store = TmgStore();
          final customer = WaterCustomerModel(
            id: 'wc_test_1',
            companyId: store.activeBusiness.id,
            branchId: store.activeBusiness.branches.first.id,
            customerCode: 'WTR-9001',
            fullName: 'Al-Mansoori Trading & Cold Storage Complex',
            phone: '+97455123456',
            address: 'Industrial Area Street 42, Doha',
            meterNumber: 'MTR-884920',
          );
          store.allWaterCustomers.add(customer);

          await tester.pumpWidget(
            _scaledApp(
              textScale: textScale,
              home: WaterBillingScreen(store: store, customerId: customer.id),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Total Outstanding'), findsOneWidget);
          expect(find.text('Submit Reading'), findsOneWidget);
        },
      );
    }
  }

  for (final textScale in <double>[1.0, 2.0]) {
    testWidgets(
      'P0-MOB-05: CatalogInventoryScreen grid renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.catalogIsGridView = true;

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(body: CatalogInventoryScreen(store: store)),
          ),
        );
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'P0-MOB-06: PosReceiptsAndCustomersSheet & AI Customer Reply Copilot render cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();
        store.currentUserRole = 'BOSS';

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: ctx,
                    isScrollControlled: true,
                    builder: (_) => PosReceiptsAndCustomersSheet(
                      store: store,
                      branchId: 'ALL',
                    ),
                  ),
                  child: const Text('Open Receipts Sheet'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Receipts Sheet'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('AI Reply'));
        await tester.pumpAndSettle();

        expect(find.text('Approve & Send WhatsApp'), findsOneWidget);
      },
    );

    testWidgets(
      'P0-MOB-04 (Registration): WaterCustomerRegistrationScreen renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: WaterCustomerRegistrationScreen(store: store),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Register Water Customer'), findsOneWidget);
      },
    );

    testWidgets(
      'P1-MOB-10: UnifiedAgendaSheet 7-column calendar renders cleanly at 320px and ${(textScale * 100).toInt()}% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = TmgStore();

        await tester.pumpWidget(
          _scaledApp(
            textScale: textScale,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: ctx,
                    isScrollControlled: true,
                    builder: (_) => UnifiedAgendaSheet(store: store),
                  ),
                  child: const Text('Open Agenda Sheet'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Agenda Sheet'));
        await tester.pumpAndSettle();

        expect(find.text('Month Calendar'), findsOneWidget);
      },
    );
  }
}
