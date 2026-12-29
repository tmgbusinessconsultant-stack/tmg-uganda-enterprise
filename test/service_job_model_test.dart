import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('service job balance', () {
    final j = ServiceJobModel(
      id: 'j1',
      customerName: 'Amina',
      serviceName: 'Screen repair',
      price: 80000,
      amountPaid: 30000,
    );
    expect(j.balance, 50000);
    expect(j.isOpen, isTrue);
    expect(ServiceJobModel.fromMap(j.toMap()).balance, 50000);
  });
}
