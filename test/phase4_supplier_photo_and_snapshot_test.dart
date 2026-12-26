import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:tmg_app/features/operations/supplier_orders_view.dart';
import 'package:tmg_app/models/supplier_order.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

const String _kSamplePngDataUri =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('tmg_sup003_004_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('SUP-003 Unit: OrderItem preserves immutable product snapshot (sku, brand, size, imageUrl) across toMap/fromMap serialization', () {
    const item = OrderItem(
      name: 'Pure Drinking Water 20L',
      sku: 'SKU-WTR-20L',
      brand: 'TMG Aqua',
      size: '20L',
      imageUrl: _kSamplePngDataUri,
      qty: 25,
      unit: 'bottles',
      expectedPrice: 4500,
    );

    final roundTripped = OrderItem.fromMap(item.toMap());
    expect(roundTripped.name, 'Pure Drinking Water 20L');
    expect(roundTripped.sku, 'SKU-WTR-20L');
    expect(roundTripped.brand, 'TMG Aqua');
    expect(roundTripped.size, '20L');
    expect(roundTripped.imageUrl, _kSamplePngDataUri);
    expect(roundTripped.qty, 25);
    expect(roundTripped.lineTotal, 112500);
  });

  testWidgets(
    'SUP-004 Widget: SupplierOrdersView renders actual visual Image previews for item snapshots, owner photos & supplier delivery photos (never raw data URI strings)',
    (tester) async {
      final store = TmgStore();
      final biz = store.activeBusiness;
      final branch = biz.branches.first;

      store.addSupplier(
        name: 'Nile Packaging Wholesalers',
        phone: '+256700333444',
        branchId: branch.id,
        initialPin: '849271',
      );
      final sup = store.suppliers.last;

      final err = store.createSupplierOrder(
        supplierId: sup.id,
        branchId: branch.id,
        items: const [
          OrderItem(
            name: 'HDPE Jerrycan 20L',
            sku: 'SKU-JRY-20',
            brand: 'NilePlast',
            size: '20L',
            imageUrl: _kSamplePngDataUri,
            qty: 10,
            unit: 'pcs',
            expectedPrice: 6000,
          ),
        ],
        bossPhotoUrls: const [_kSamplePngDataUri],
        neededBy: DateTime.now().add(const Duration(days: 1)),
      );
      expect(err, isNull);

      final createdOrder = store.supplierOrders.first;
      final idx = store.allSupplierOrders.indexWhere(
        (o) => o.id == createdOrder.id,
      );
      store.allSupplierOrders[idx] = store.allSupplierOrders[idx].copyWith(
        supplierPhotoUrls: const [_kSamplePngDataUri],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SupplierOrdersView(store: store, defaultBranchId: branch.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Nile Packaging Wholesalers'));
      await tester.pumpAndSettle();

      expect(find.textContaining('SKU: SKU-JRY-20'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(3));
      expect(find.textContaining('data:image/png;base64'), findsNothing);
    },
  );
}
