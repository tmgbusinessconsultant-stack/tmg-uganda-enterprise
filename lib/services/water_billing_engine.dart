import '../models/water_billing_models.dart';
import '../models/water_customer_model.dart';

class WaterBillingEngine {
  static double consumptionFor(double previous, double current) {
    final c = current - previous;
    return c < 0 ? 0 : c;
  }

  static double chargeFor(double consumption, double pricePerUnit) {
    return consumption * pricePerUnit;
  }

  static WaterBillModel? buildBill({
    required List<WaterBillModel> existingBills,
    required WaterCustomerModel customer,
    required WaterMeterReadingModel approvedReading,
    required WaterTariffModel tariff,
    required String branchId,
    required double arrears,
  }) {
    final exists = existingBills.any(
      (b) =>
          b.companyId == customer.companyId &&
          b.customerId == customer.id &&
          b.billingPeriod == approvedReading.billingPeriod,
    );
    if (exists) return null;
    final charge = chargeFor(approvedReading.consumption, tariff.pricePerUnit);
    final total = charge + arrears;
    return WaterBillModel(
      id: 'wbill_${DateTime.now().microsecondsSinceEpoch}_${existingBills.length}',
      billNumber:
          'WBILL-${approvedReading.billingPeriod}-${customer.customerCode}',
      companyId: customer.companyId,
      branchId: branchId,
      customerId: customer.id,
      customerName: customer.fullName,
      meterNumber: customer.meterNumber,
      billingPeriod: approvedReading.billingPeriod,
      previousReading: approvedReading.previousReading,
      currentReading: approvedReading.currentReading,
      consumption: approvedReading.consumption,
      tariffPerUnit: tariff.pricePerUnit,
      currencyCode: tariff.currencyCode,
      tariffVersion: tariff.version,
      currentCharge: charge,
      arrearsCarriedForward: arrears,
      totalAmount: total,
    );
  }

  static WaterBillModel applyPayment(WaterBillModel bill, double amount) {
    final newPaid = bill.amountPaid + amount;
    WaterBillStatus status;
    if (newPaid <= 0) {
      status = WaterBillStatus.unpaid;
    } else if (newPaid < bill.totalAmount) {
      status = WaterBillStatus.partial;
    } else {
      status = WaterBillStatus.paid;
    }
    return bill.copyWith(amountPaid: newPaid, status: status);
  }

  static double arrearsFor(String customerId, List<WaterBillModel> bills) {
    double sum = 0;
    for (final b in bills) {
      if (b.customerId == customerId && b.status != WaterBillStatus.paid) {
        sum += b.balanceDue;
      }
    }
    return sum;
  }
}
