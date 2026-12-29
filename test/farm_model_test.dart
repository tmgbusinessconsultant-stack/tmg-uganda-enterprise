import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';

void main() {
  test('farm plot + record roundtrip', () {
    final p = FarmPlotModel(
      id: 'a1',
      name: 'Shamba A',
      crop: 'Maize',
      acres: 2,
    );
    expect(FarmPlotModel.fromMap(p.toMap()).acres, 2);
    final r = FarmRecordModel(
      id: 'r1',
      plotId: 'a1',
      type: 'input',
      amount: 50000,
    );
    expect(r.isCost, isTrue);
    final s = FarmRecordModel.fromMap(
      FarmRecordModel(
        id: 'r2',
        plotId: 'a1',
        type: 'sale',
        amount: 200000,
        qtyKg: 400,
      ).toMap(),
    );
    expect(s.isCost, isFalse);
    expect(s.qtyKg, 400);
  });
}
