import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('order totals with modifiers, service, tip, discount', () {
    final o = RestaurantOrderModel(
      id: 'o1',
      businessId: 'biz_test_rest',
      orderNumber: 'ORD-001',
      tableOrCustomer: 'Table 4',
      itemsSummary: 'Pilau',
      totalUGX: 0,
      discount: 1000,
      serviceChargePct: 10,
      tip: 2000,
      amountPaid: 5000,
      lines: [
        RestaurantOrderLine(
          name: 'Pilau',
          qty: 2,
          unitPrice: 10000,
          modifiers: 'extra meat',
          modifierDelta: 3000,
        ),
      ],
    );
    expect(o.linesTotal, 26000);
    expect(o.grandTotal, 26000 - 1000 + 2600 + 2000);
    expect(o.balance, o.grandTotal - 5000);
    final back = RestaurantOrderModel.fromMap(o.toMap());
    expect(back.lines.single.modifiers, 'extra meat');
    expect(back.grandTotal, o.grandTotal);
  });
  test('old order defaults', () {
    final o = RestaurantOrderModel.fromMap({
      'id': 'x',
      'businessId': 'biz_test_rest',
      'orderNumber': 'ORD-9',
      'tableOrCustomer': 'T1',
      'itemsSummary': 'Chips',
      'totalUGX': 5000,
    });
    expect(o.grandTotal, 5000);
    expect(o.isOpen, isTrue);
    expect(o.lines, isEmpty);
  });
}
