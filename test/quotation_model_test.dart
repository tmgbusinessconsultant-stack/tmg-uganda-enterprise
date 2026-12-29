import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('quotation balance', () {
    final q = QuotationModel(
      id: 'q1',
      customerName: 'Builder',
      total: 2000000,
      depositPaid: 500000,
      status: 'sent',
    );
    expect(q.balance, 1500000);
    expect(q.isOpen, isTrue);
    expect(QuotationModel.fromMap(q.toMap()).balance, 1500000);
  });
}
