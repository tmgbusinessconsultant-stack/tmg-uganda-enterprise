import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/l10n/app_localizations.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';
import 'package:tmg_app/widgets/tmg_enterprise_empty_state.dart';
import 'package:tmg_app/widgets/tmg_language_switcher_button.dart';

void main() {
  test('Global default currencyCode is USD across core models', () {
    final item = CatalogItemModel(
      id: 'item_1',
      branchId: 'br_hq',
      name: 'Enterprise Router',
      category: 'Hardware',
      sellingPriceUGX: 120.0,
    );
    final receipt = PosReceiptModel(
      id: 'rcp_id_1',
      receiptNumber: 'RCP-1001',
      branchId: 'br_hq',
      branchName: 'HQ Branch',
      createdAt: DateTime.utc(2026, 12, 11),
      cashierName: 'Staff 01',
      customerName: 'Global Client',
      items: const [],
      subtotalUGX: 120.0,
      taxAmount: 0.0,
      finalTotalUGX: 120.0,
      paymentMethod: PaymentMethod.values.first,
    );
    expect(item.currencyCode, 'USD');
    expect(receipt.currencyCode, 'USD');
  });

  testWidgets(
    'TmgLanguageSwitcherButton switches app directionality to RTL for Arabic',
    (tester) async {
      final store = TmgStore();
      await tester.pumpWidget(
        ListenableBuilder(
          listenable: store,
          builder: (context, _) => MaterialApp(
            locale: store.preferredLanguageCode.isNotEmpty
                ? Locale(store.preferredLanguageCode)
                : const Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              appBar: AppBar(
                actions: [TmgLanguageSwitcherButton(store: store)],
              ),
              body: Builder(
                builder: (ctx) => Text('DIR:${Directionality.of(ctx).name}'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('DIR:ltr'), findsOneWidget);

      await tester.tap(find.byType(TmgLanguageSwitcherButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('العربية (RTL)'));
      await tester.pumpAndSettle();

      expect(store.preferredLanguageCode, 'ar');
      expect(find.text('DIR:rtl'), findsOneWidget);
    },
  );

  testWidgets(
    'TmgEnterpriseEmptyState renders title, guidance, and primary CTA',
    (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TmgEnterpriseEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'No Inventory Items Yet',
              subtitle: 'Add your first product or import a catalog CSV to start selling.',
              actionLabel: 'Add First Item',
              onAction: () => tapped = true,
            ),
          ),
        ),
      );
      expect(find.text('No Inventory Items Yet'), findsOneWidget);
      await tester.tap(find.text('Add First Item'));
      expect(tapped, isTrue);
    },
  );
}
