import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/pos_receipt_model.dart';

void main() {
  test('split tenders roundtrip on receipt map', () {
    final r = PosReceiptModel(
      id: '1',
      receiptNumber: 'R1',
      branchId: 'br_1',
      branchName: 'Main',
      cashierName: 'A',
      items: const [],
      finalTotal: 10000,
      paymentTenders: const [
        PaymentTender(method: PaymentMethod.cash, amount: 6000),
        PaymentTender(method: PaymentMethod.mtnMomo, amount: 4000),
      ],
      createdAt: DateTime(2026),
    );
    final back = PosReceiptModel.fromMap(r.toMap());
    expect(back.isSplitPayment, isTrue);
    expect(back.tenderedTotal, 10000);
    expect(back.paymentTenders.last.method, PaymentMethod.mtnMomo);
  });
}
