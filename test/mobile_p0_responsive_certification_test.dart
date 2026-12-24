import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/features/water/water_billing_screen.dart';
import 'package:tmg_app/models/water_customer_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  for (final width in <double>[320.0, 360.0]) {
    for (final textScale in <double>[1.0, 1.5, 2.0]) {
      testWidgets(
        'P0-MOB-03 & P0-MOB-04: WaterBillingScreen renders cleanly with zero overflow at ${width.toInt()}px and ${(textScale * 100).toInt()}% text scale',
        (tester) async {
          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details);
          };

          try {
            tester.view.physicalSize = Size(width, 760);
            tester.view.devicePixelRatio = 1.0;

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
              MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 760),
                  textScaler: TextScaler.linear(textScale),
                ),
                child: MaterialApp(
                  home: WaterBillingScreen(
                    store: store,
                    customerId: customer.id,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Total Outstanding'), findsOneWidget);
            expect(find.text('Submit Reading'), findsOneWidget);
            expect(
              errors.where((e) => e.exceptionAsString().contains('overflowed')),
              isEmpty,
            );
          } finally {
            FlutterError.onError = prevOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          }
        },
      );
    }
  }
}
