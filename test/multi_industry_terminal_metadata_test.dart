import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tmg_app/core/constants/business_types.dart';
import 'package:tmg_app/features/retail/worker_terminal_screen.dart';
import 'package:tmg_app/features/sectors/agriculture_workspace_screen.dart';
import 'package:tmg_app/features/sectors/logistics_workspace_screen.dart';
import 'package:tmg_app/features/sectors/pharmacy_workspace_screen.dart';
import 'package:tmg_app/l10n/app_localizations.dart';
import 'package:tmg_app/models/business_model.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

void main() {
  setUpAll(() {
    final dir = Directory.systemTemp.createTempSync('tmg_multi_industry_');
    Hive.init(dir.path);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  TmgStore createStore({
    BusinessType type = BusinessType.pharmacy,
    String? currencyCode,
    double price = 45,
  }) {
    final config = BusinessTypeConfig.configs[type]!;
    final currency =
        currencyCode ??
        (type == BusinessType.retail ||
                type == BusinessType.pharmacy ||
                type == BusinessType.rentals
            ? 'QAR'
            : 'UGX');
    final store = TmgStore();
    store.registerNewClient(
      businessName: 'Sample ${config.title}',
      bossName: 'Amina Hassan',
      bossPin: '8492',
      phone: currency == 'QAR' ? '+9745550202' : '+256700000000',
      type: type,
      planName: 'Starter',
      feeUGX: 0,
      branchName: 'Main ${config.branchLabel}',
      openTime: '08:00',
      closeTime: '23:00',
      managerPin: '4829',
      currencyCode: currency,
      countryCode: currency == 'QAR' ? 'QA' : 'UG',
    );
    final biz = store.businesses.last;
    store.businesses.removeWhere((b) => b.id != biz.id);
    final branch = biz.branches.first;
    branch.workers.add(
      WorkerModel(
        id: 'worker_${type.name}',
        name: 'Tariq',
        branchId: branch.id,
        pin: '7391',
        role: 'WORKER',
      ),
    );
    store.currentUserRole = 'WORKER';
    store.loggedInBranchId = branch.id;
    final item = CatalogItemModel(
      id: 'item_${type.name}',
      businessId: biz.id,
      branchId: branch.id,
      name: config.itemLabel,
      category: 'Terminal',
      costPriceUGX: 10,
      sellingPriceUGX: price,
      stockQty: 100,
      reorderLevel: 10,
      trackStock: true,
    );
    store.addCatalogItem(item);
    store.addToCart(item, 1);
    return store;
  }

  Widget app(
    TmgStore store, {
    Locale locale = const Locale('en'),
    ThemeData? theme,
    double textScale = 1,
  }) => MaterialApp(
    theme: theme,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(body: WorkerTerminalScreen(store: store)),
  );

  Future<void> unlock(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const Key('pos_unlock_pin_field')),
      '7391',
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    final unlockButton = find.byKey(const Key('pos_unlock_button'));
    await tester.tap(unlockButton);
    await tester.pumpAndSettle();
  }

  void expectNoFlutterException(WidgetTester tester, String context) {
    final exception = tester.takeException();
    expect(
      exception,
      isNull,
      reason:
          '$context: ${exception is FlutterError ? exception.toStringDeep() : exception}',
    );
  }

  group('Multi-Industry Terminal & Role Metadata Contract (All 13 Sectors)', () {
    test('1. All 13 configs define terminal labels, home titles, and three quick actions', () {
      expect(BusinessTypeConfig.configs.length, 13);
      for (final type in BusinessType.values) {
        final config = BusinessTypeConfig.configs[type]!;
        expect(config.terminalName.trim(), isNotEmpty);
        expect(config.itemLabel.trim(), isNotEmpty);
        expect(config.unitLabel.trim(), isNotEmpty);
        expect(config.branchLabel.trim(), isNotEmpty);
        expect(config.staffLabel.trim(), isNotEmpty);
        expect(config.checkoutVerb.trim(), isNotEmpty);
        expect(config.customerLabel.trim(), isNotEmpty);
        expect(config.invoiceLabel.trim(), isNotEmpty);
        expect(config.stockLabel.trim(), isNotEmpty);
        expect(config.documentsLabel.trim(), isNotEmpty);
        expect(config.supervisorHomeTitle.trim(), isNotEmpty);
        expect(config.accountantHomeTitle.trim(), isNotEmpty);
        expect(config.ownerHomeTitle.trim(), isNotEmpty);
        expect(config.sectorQuickActions.length, greaterThanOrEqualTo(3));
      }

      expect(
        BusinessTypeConfig.configs[BusinessType.pharmacy]!.terminalName,
        'Pharmacy Counter',
      );
      expect(
        BusinessTypeConfig.configs[BusinessType.pharmacy]!.customerLabel,
        'Patient',
      );
      expect(
        BusinessTypeConfig.configs[BusinessType.school]!.terminalName,
        'Fee Collection Desk',
      );
      expect(
        BusinessTypeConfig.configs[BusinessType.school]!.customerLabel,
        'Student / Guardian',
      );
      expect(
        BusinessTypeConfig.configs[BusinessType.sacco]!.terminalName,
        'Teller Desk',
      );
      expect(
        BusinessTypeConfig.configs[BusinessType.sacco]!.customerLabel,
        'Member',
      );
      expect(
        BusinessTypeConfig.configs[BusinessType.water]!.terminalName,
        'Collection Point',
      );
      expect(
        BusinessTypeConfig.configs[BusinessType.water]!.customerLabel,
        'Subscriber',
      );
    });

    testWidgets(
      '2. Pharmacy terminal keeps dynamic labels and utility actions without duplicate Team Chat',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        final store = createStore();
        await tester.pumpWidget(app(store));
        await tester.pumpAndSettle();

        expect(
          find.text('Pharmacy Counter • PHARMACY / DRUG SHOP / CLINIC'),
          findsOneWidget,
        );
        expect(find.textContaining('Worker POS terminal'), findsNothing);
        await unlock(tester);

        expect(find.textContaining('Sample Pharmacy'), findsOneWidget);
        expect(
          find.textContaining('Pharmacist / Dispenser: Tariq'),
          findsOneWidget,
        );
        expect(find.text('Pick Patient'), findsOneWidget);
        expect(
          find.byKey(const Key('pos_ai_assistant_button')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('pos_team_chat_button')), findsNothing);
        expect(
          find.byKey(const Key('pos_worker_account_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pos_lock_terminal_button')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('pos_sector_action_0')), findsOneWidget);
        expectNoFlutterException(tester, '1280px pharmacy terminal');
      },
    );

    testWidgets('3. Pharmacy terminal fits 375x812 with no overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final store = createStore();
      await tester.pumpWidget(app(store));
      await tester.pumpAndSettle();
      await unlock(tester);
      expect(find.textContaining('Sample Pharmacy'), findsOneWidget);
      expect(find.byKey(const Key('pos_ai_assistant_button')), findsOneWidget);
      expect(
        find.byKey(const Key('pos_worker_account_button')),
        findsOneWidget,
      );
      expectNoFlutterException(tester, '375px pharmacy terminal');
    });

    testWidgets(
      '4. Checkout verb and currency are metadata-driven for every industry',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);

        for (final type in BusinessType.values) {
          final config = BusinessTypeConfig.configs[type]!;
          final store = createStore(type: type);
          await tester.pumpWidget(app(store));
          await tester.pumpAndSettle();
          await unlock(tester);
          final checkout = find.byKey(const Key('pos_complete_sale_button'));
          await tester.ensureVisible(checkout);
          expect(
            find.descendant(
              of: checkout,
              matching: find.text(
                '${config.checkoutVerb} ${store.formatMoney(45)}',
              ),
            ),
            findsOneWidget,
            reason: 'Missing configured checkout label for ${type.name}',
          );
          expect(find.textContaining('CURRENT POS CART'), findsNothing);
          expect(find.byKey(const Key('pos_team_chat_button')), findsNothing);
          expectNoFlutterException(tester, '${type.name} checkout');
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      '5. Worker terminal stays within bounds at phone, tablet, desktop and 200% Arabic text',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);
        tester.view.devicePixelRatio = 1;
        const types = [
          BusinessType.pharmacy,
          BusinessType.school,
          BusinessType.sacco,
          BusinessType.restaurant,
          BusinessType.water,
        ];
        const sizes = [
          Size(360, 800),
          Size(375, 812),
          Size(768, 1024),
          Size(1280, 900),
        ];

        for (final size in sizes) {
          tester.view.physicalSize = size;
          for (final type in types) {
            final store = createStore(type: type);
            await tester.pumpWidget(app(store));
            await tester.pumpAndSettle();
            await unlock(tester);
            expectNoFlutterException(tester, '${size.width}px ${type.name}');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          }
        }

        tester.view.physicalSize = const Size(375, 812);
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        final store = createStore(type: BusinessType.pharmacy);
        await tester.pumpWidget(
          app(
            store,
            locale: const Locale('ar'),
            theme: ThemeData.dark(useMaterial3: true),
            textScale: 2,
          ),
        );
        await tester.pumpAndSettle();
        await unlock(tester);
        expect(
          find.byKey(const Key('pos_ai_assistant_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pos_lock_terminal_button')),
          findsOneWidget,
        );
        await tester.drag(find.byType(ListView).first, const Offset(0, -1800));
        await tester.pumpAndSettle();
        final taxRate = find.byKey(const Key('pos_vat_rate_input'));
        await tester.ensureVisible(taxRate);
        await tester.enterText(taxRate, '18');
        await tester.pump();
        expectNoFlutterException(tester, 'Arabic 200% mobile pharmacy');
      },
    );

    testWidgets('6. Pharmacy sector quick action opens its existing workflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final store = createStore(type: BusinessType.pharmacy);
      await tester.pumpWidget(app(store));
      await tester.pumpAndSettle();
      await unlock(tester);
      await tester.tap(find.byKey(const Key('pos_sector_action_0')));
      await tester.pumpAndSettle();
      expect(find.byType(PharmacyWorkspaceScreen), findsOneWidget);
      expectNoFlutterException(tester, 'pharmacy quick action destination');
    });

    testWidgets(
      '7. Workers cannot see agriculture or logistics cost and profit details',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);

        final agriculture = TmgStore()..enterDemoWorkspace(role: 'WORKER');
        agriculture.addFarmPlot(name: 'Test Plot', crop: 'Beans');
        final plot = agriculture.farmPlots.first;
        agriculture.addFarmRecord(plotId: plot.id, type: 'input', amount: 100);
        agriculture.addFarmRecord(plotId: plot.id, type: 'sale', amount: 500);
        await tester.pumpWidget(
          MaterialApp(home: AgricultureWorkspaceScreen(store: agriculture)),
        );
        await tester.pumpAndSettle();
        expect(find.text(agriculture.formatMoney(400)), findsNothing);
        expect(find.text('profit'), findsNothing);

        final logistics = TmgStore()..enterDemoWorkspace(role: 'WORKER');
        logistics.addTrip(
          fromPlace: 'Origin',
          toPlace: 'Destination',
          freightCharge: 1000,
          fuelCost: 400,
        );
        await tester.pumpWidget(
          MaterialApp(home: LogisticsWorkspaceScreen(store: logistics)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Profit'), findsNothing);
        await tester.tap(find.text('Origin to Destination'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Fuel'), findsNothing);
        expect(find.textContaining('Profit'), findsNothing);
        expect(find.textContaining(logistics.formatMoney(600)), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
