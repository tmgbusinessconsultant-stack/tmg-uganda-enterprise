import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/pos/pos_held_order_store.dart';

void main() {
  test('held order survives encode/decode with discount and tax', () {
    final orders = [
      {
        'id': '1',
        'branchId': 'br_1',
        'items': [
          {'itemId': 'a', 'quantity': 2},
        ],
        'customerName': 'Anita',
        'discount': '10',
        'discountType': 'PERCENT',
        'taxRate': '18',
        'taxInclusive': true,
      },
    ];
    final back = PosHeldOrderStore.decode(PosHeldOrderStore.encode(orders));
    expect(back.single['discount'], '10');
    expect((back.single['items'] as List).single['quantity'], 2);
    expect(PosHeldOrderStore.decode('broken'), isEmpty);
    expect(PosHeldOrderStore.keyFor('biz', 'br_1'), 'biz_br_1');
  });
}
