import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('rx roundtrip keeps lines, status, balance', () {
    final rx = PharmacyPrescriptionModel(
      id: 'rx1',
      businessId: 'biz_test_rx',
      patientName: 'Amina',
      medicinesSummary: 'Amoxicillin',
      totalFeeUGX: 10000,
      amountPaid: 4000,
      status: 'partial',
      prescriberRegNo: 'MCT-123',
      lines: [
        PharmacyRxLine(
          catalogItemId: 'c1',
          prescribedText: 'Amox 500mg',
          dispensedName: 'Amoxicillin 500mg',
          qtyPrescribed: 21,
          qtyDispensed: 14,
          batchNumber: 'B9',
          unitPrice: 200,
          isControlled: false,
        ),
      ],
    );
    final back = PharmacyPrescriptionModel.fromMap(rx.toMap());
    expect(back.rxStatus, RxStatus.partial);
    expect(back.balance, 6000);
    expect(back.lines.single.isComplete, isFalse);
    expect(back.lines.single.lineTotal, 2800);
    expect(back.prescriberRegNo, 'MCT-123');
  });
  test('old saved rx defaults safely', () {
    final back = PharmacyPrescriptionModel.fromMap({
      'id': 'old',
      'businessId': 'biz_test_rx',
      'patientName': 'Juma',
      'medicinesSummary': 'PCM',
      'totalFeeUGX': 500,
    });
    expect(back.rxStatus, RxStatus.received);
    expect(back.lines, isEmpty);
    expect(back.payer, 'cash');
  });
  test('rx older than 7 days is expired', () {
    final rx = PharmacyPrescriptionModel(
      id: 'r',
      businessId: 'biz_test_rx',
      patientName: 'P',
      medicinesSummary: 'X',
      totalFeeUGX: 0,
      rxDate: DateTime.now().subtract(const Duration(days: 8)),
    );
    expect(rx.rxExpired, isTrue);
  });
}
