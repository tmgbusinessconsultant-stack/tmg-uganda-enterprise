import 'catalog_item_model.dart';

class CartItemModel {
  final CatalogItemModel item;

  int quantity;

  CartItemModel({
    required this.item,
    required this.quantity,
  });

  double get total =>
      quantity * item.sellingPriceUGX;
}
