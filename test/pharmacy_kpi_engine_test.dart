import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/models/catalog_item_model.dart';
import 'package:tmg_app/models/v4_sectors_model.dart';
import 'package:tmg_app/services/analytics/pharmacy_kpi_engine.dart';

void main() {
  test('pharmacy kpis', () {
    final now = DateTime(2026, 12, 29);
    final k = PharmacyKpiEngine.compute([
      CatalogItemModel(
        id: '1',
        branchId: 'b',
        name: 'A',
        costPriceUGX: 100,
        sellingPriceUGX: 150,
        stockQty: 10,
        unitsSold: 5,
        expiryDate: now.add(const Duration(days: 30)),
      ),
      CatalogItemModel(
        id: '2',
        branchId: 'b',
        name: 'B',
        costPriceUGX: 100,
        sellingPriceUGX: 150,
        stockQty: 10,
        unitsSold: 0,
        expiryDate: now.add(const Duration(days: 365)),
      ),
    ], now: now);
    expect(k.expiryExposure, 0.5);
    expect(k.deadStockShare, 0.5);
    expect(k.expiredShare, 0);
    expect(k.base.stockoutRate, 0);
    expect(k.expiry30Value, 1000);
    expect(k.noExpiryShare, 0);
  });

  test('true fill rate counts unfilled', () {
    PharmacyPrescriptionModel rx(String st) => PharmacyPrescriptionModel(
      id: st,
      businessId: 'biz_test_rx',
      patientName: 'P',
      medicinesSummary: 'M',
      totalFeeUGX: 0,
      status: st,
    );
    final k = PharmacyKpiEngine.compute(
      [],
      prescriptions: [
        rx('dispensed'),
        rx('dispensed'),
        rx('partial'),
        rx('unfilled'),
        rx('received'),
      ],
    );
    expect(k.fillRate, closeTo(0.625, 1e-9));
    expect(PharmacyKpiEngine.compute([]).fillRate, isNull);
    final q = PharmacyKpiEngine.compute(
      [],
      prescriptions: [
        PharmacyPrescriptionModel(
          id: 'q',
          businessId: 'biz_test_rx',
          patientName: 'P',
          medicinesSummary: 'M',
          totalFeeUGX: 0,
          status: 'partial',
          lines: [
            PharmacyRxLine(
              prescribedText: 'A',
              qtyPrescribed: 10,
              qtyDispensed: 9,
            ),
            PharmacyRxLine(
              prescribedText: 'B',
              qtyPrescribed: 10,
              qtyDispensed: 0,
            ),
          ],
        ),
      ],
    );
    expect(q.fillRate, closeTo(0.45, 1e-9));
  });
}
