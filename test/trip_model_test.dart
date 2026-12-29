import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('trip profit and balance', () {
    final t = TripModel(
      id: 't1',
      fromPlace: 'Dar',
      toPlace: 'Mwanza',
      freightCharge: 1500000,
      fuelCost: 600000,
      otherCost: 100000,
      amountPaid: 500000,
    );
    expect(t.profit, 800000);
    expect(t.balance, 1000000);
    expect(t.isActive, isTrue);
    expect(TripModel.fromMap(t.toMap()).profit, 800000);
  });
}
