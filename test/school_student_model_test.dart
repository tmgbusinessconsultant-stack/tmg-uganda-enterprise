import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('student ledger roundtrip + collection %', () {
    final st = SchoolStudentModel(
      id: 's1',
      businessId: 'biz_test_sch',
      admissionNumber: 'STD-001',
      studentName: 'Neema',
      className: 'Std 5',
      termFeesBilledUGX: 800000,
      termFeesPaidUGX: 600000,
      isBoarding: true,
      charges: [
        SchoolFeeCharge(term: 'Term 1', label: 'Tuition', amount: 800000),
      ],
      payments: [
        SchoolFeePayment(
          amount: 600000,
          method: 'M-Pesa',
          reference: 'QK123',
          receiptNo: 'RCPT-1',
        ),
      ],
    );
    expect(st.feeBalanceUGX, 200000);
    expect(st.collectionPct, 75);
    final back = SchoolStudentModel.fromMap(st.toMap());
    expect(back.payments.single.reference, 'QK123');
    expect(back.charges.single.label, 'Tuition');
    expect(back.isBoarding, isTrue);
  });
  test('old student defaults active', () {
    final st = SchoolStudentModel.fromMap({
      'id': 'x',
      'businessId': 'biz_test_sch',
      'admissionNumber': 'STD-9',
      'studentName': 'Juma',
      'className': 'P.1',
      'termFeesBilledUGX': 100,
    });
    expect(st.studentStatus, 'active');
    expect(st.payments, isEmpty);
  });
}
