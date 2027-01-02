import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/features/inventory/catalog_inventory_screen.dart';
import 'package:tmg_app/features/platform_v2/presentation/p3_marketplace_growth_tab.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/services/offline/tmg_store.dart';

import 'helpers/test_app_harness.dart';

void main() {
  // Valid 1x1 transparent PNG encoded as data URI
  final samplePngBytes = Uint8List.fromList(<int>[
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    0,
    0,
    0,
    13,
    73,
    72,
    68,
    82,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    1,
    8,
    6,
    0,
    0,
    0,
    31,
    21,
    196,
    137,
    0,
    0,
    0,
    10,
    73,
    68,
    65,
    84,
    120,
    156,
    99,
    0,
    1,
    0,
    0,
    5,
    0,
    1,
    13,
    10,
    45,
    180,
    0,
    0,
    0,
    0,
    73,
    69,
    78,
    68,
    174,
    66,
    96,
    130,
  ]);
  final sampleDataUri = 'data:image/png;base64,${base64Encode(samplePngBytes)}';

  testWidgets(
    'Boss saved item photo persists on CatalogItemModel and renders on CatalogInventoryScreen & Marketplace',
    (tester) async {
      final store = TmgStore();
      final branchId = store.activeBusiness.branches.first.id;
      final item = CatalogItemModel(
        id: 'item_photo_test_01',
        businessId: store.activeBusiness.id,
        branchId: branchId,
        name: 'Executive Espresso Machine',
        category: 'Equipment',
        costPriceUGX: 800,
        sellingPriceUGX: 1200,
        stockQty: 5,
      );
      store.allCatalogItems.insert(0, item);

      // Boss uploads & saves photo on the item
      store.toggleProductMarketplace(
        itemId: item.id,
        publish: true,
        imageUrl: sampleDataUri,
        description: 'Commercial 2-group espresso machine',
      );

      final savedItem = store.allCatalogItems.firstWhere(
        (i) => i.id == item.id,
      );
      expect(savedItem.imageUrl, sampleDataUri);
      expect(savedItem.isPublishedToMarketplace, isTrue);

      // PublicMarketplaceListing carries the saved photo
      final listing = PublicMarketplaceListing.fromBusinessAndProduct(
        biz: store.activeBusiness,
        item: savedItem,
      );
      expect(listing.imageUrl, sampleDataUri);

      // CatalogInventoryScreen renders the saved Image widget on the item row
      await tester.pumpWidget(
        wrapTestableWidget(
          Scaffold(body: CatalogInventoryScreen(store: store)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Executive Espresso Machine'), findsOneWidget);
      expect(find.byType(Image), findsAtLeastNWidgets(1));
    },
  );
}
