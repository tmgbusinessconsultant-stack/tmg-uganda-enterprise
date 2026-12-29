enum WaterReadingStatus { pendingApproval, approved, rejected }

extension WaterReadingStatusX on WaterReadingStatus {
  String get label {
    switch (this) {
      case WaterReadingStatus.pendingApproval:
        return 'Pending Approval';
      case WaterReadingStatus.approved:
        return 'Approved';
      case WaterReadingStatus.rejected:
        return 'Rejected';
    }
  }
}

enum WaterBillStatus { unpaid, partial, paid, overdue }

extension WaterBillStatusX on WaterBillStatus {
  String get label {
    switch (this) {
      case WaterBillStatus.unpaid:
        return 'Unpaid';
      case WaterBillStatus.partial:
        return 'Partial';
      case WaterBillStatus.paid:
        return 'Paid';
      case WaterBillStatus.overdue:
        return 'Overdue';
    }
  }
}

class WaterTariffModel {
  final String id;
  final String companyId;
  final int version;
  final double pricePerUnit;
  final String currencyCode;
  final DateTime effectiveDate;
  final bool active;
  WaterTariffModel({
    required this.id,
    required this.companyId,
    required this.version,
    required this.pricePerUnit,
    required this.currencyCode,
    DateTime? effectiveDate,
    this.active = true,
  }) : effectiveDate = effectiveDate ?? DateTime.now();
  WaterTariffModel copyWith({bool? active}) => WaterTariffModel(
    id: id,
    companyId: companyId,
    version: version,
    pricePerUnit: pricePerUnit,
    currencyCode: currencyCode,
    effectiveDate: effectiveDate,
    active: active ?? this.active,
  );
  Map<String, dynamic> toMap() => {
    'id': id,
    'companyId': companyId,
    'version': version,
    'pricePerUnit': pricePerUnit,
    'currencyCode': currencyCode,
    'effectiveDate': effectiveDate.toIso8601String(),
    'active': active,
  };
  factory WaterTariffModel.fromMap(Map<String, dynamic> m) => WaterTariffModel(
    id: (m['id'] as String?) ?? 'wtar_1',
    companyId: (m['companyId'] as String?) ?? 'biz_001',
    version: (m['version'] as num?)?.toInt() ?? 1,
    pricePerUnit: (m['pricePerUnit'] as num?)?.toDouble() ?? 400.0,
    currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
    effectiveDate: m['effectiveDate'] != null
        ? DateTime.tryParse(m['effectiveDate'] as String)
        : null,
    active: (m['active'] as bool?) ?? true,
  );
}

class WaterMeterReadingModel {
  final String id;
  final String companyId;
  final String customerId;
  final String customerName;
  final String meterNumber;
  final String billingPeriod;
  final double previousReading;
  final double currentReading;
  final double consumption;
  final String readBy;
  final String? photoId;
  final WaterReadingStatus status;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  WaterMeterReadingModel({
    required this.id,
    required this.companyId,
    required this.customerId,
    this.customerName = '',
    this.meterNumber = '',
    required this.billingPeriod,
    required this.previousReading,
    required this.currentReading,
    required this.readBy,
    this.photoId,
    this.status = WaterReadingStatus.pendingApproval,
    DateTime? createdAt,
    this.reviewedAt,
    this.reviewedBy,
  }) : consumption = (currentReading - previousReading).clamp(
         0,
         double.infinity,
       ),
       createdAt = createdAt ?? DateTime.now();
  WaterMeterReadingModel copyWith({
    WaterReadingStatus? status,
    DateTime? reviewedAt,
    String? reviewedBy,
  }) => WaterMeterReadingModel(
    id: id,
    companyId: companyId,
    customerId: customerId,
    customerName: customerName,
    meterNumber: meterNumber,
    billingPeriod: billingPeriod,
    previousReading: previousReading,
    currentReading: currentReading,
    readBy: readBy,
    photoId: photoId,
    status: status ?? this.status,
    createdAt: createdAt,
    reviewedAt: reviewedAt ?? this.reviewedAt,
    reviewedBy: reviewedBy ?? this.reviewedBy,
  );
  Map<String, dynamic> toMap() => {
    'id': id,
    'companyId': companyId,
    'customerId': customerId,
    'customerName': customerName,
    'meterNumber': meterNumber,
    'billingPeriod': billingPeriod,
    'previousReading': previousReading,
    'currentReading': currentReading,
    'consumption': consumption,
    'readBy': readBy,
    'photoId': photoId,
    'status': status.index,
    'createdAt': createdAt.toIso8601String(),
    'reviewedAt': reviewedAt?.toIso8601String(),
    'reviewedBy': reviewedBy,
  };
  factory WaterMeterReadingModel.fromMap(Map<String, dynamic> m) {
    final sIdx = (m['status'] as num?)?.toInt() ?? 0;
    return WaterMeterReadingModel(
      id: (m['id'] as String?) ?? 'wrd_0',
      companyId: (m['companyId'] as String?) ?? 'biz_001',
      customerId: (m['customerId'] as String?) ?? '',
      customerName: (m['customerName'] as String?) ?? '',
      meterNumber: (m['meterNumber'] as String?) ?? '',
      billingPeriod: (m['billingPeriod'] as String?) ?? '2026-11',
      previousReading: (m['previousReading'] as num?)?.toDouble() ?? 0.0,
      currentReading: (m['currentReading'] as num?)?.toDouble() ?? 0.0,
      readBy: (m['readBy'] as String?) ?? 'Staff',
      photoId: m['photoId'] as String?,
      status: WaterReadingStatus
          .values[sIdx.clamp(0, WaterReadingStatus.values.length - 1)],
      createdAt: m['createdAt'] != null
          ? DateTime.tryParse(m['createdAt'] as String)
          : null,
      reviewedAt: m['reviewedAt'] != null
          ? DateTime.tryParse(m['reviewedAt'] as String)
          : null,
      reviewedBy: m['reviewedBy'] as String?,
    );
  }
}

class WaterBillModel {
  final String id;
  final String billNumber;
  final String companyId;
  final String branchId;
  final String customerId;
  final String customerName;
  final String meterNumber;
  final String billingPeriod;
  final double previousReading;
  final double currentReading;
  final double consumption;
  final double tariffPerUnit;
  final String currencyCode;
  final int tariffVersion;
  final double currentCharge;
  final double arrearsCarriedForward;
  final double totalAmount;
  final double amountPaid;
  final WaterBillStatus status;
  final DateTime createdAt;
  final DateTime dueDate;
  WaterBillModel({
    required this.id,
    required this.billNumber,
    required this.companyId,
    required this.branchId,
    required this.customerId,
    required this.customerName,
    required this.meterNumber,
    required this.billingPeriod,
    required this.previousReading,
    required this.currentReading,
    required this.consumption,
    required this.tariffPerUnit,
    required this.currencyCode,
    required this.tariffVersion,
    required this.currentCharge,
    this.arrearsCarriedForward = 0.0,
    required this.totalAmount,
    this.amountPaid = 0.0,
    this.status = WaterBillStatus.unpaid,
    DateTime? createdAt,
    DateTime? dueDate,
  }) : createdAt = createdAt ?? DateTime.now(),
       dueDate = dueDate ?? DateTime.now().add(const Duration(days: 15));
  double get balanceDue => (totalAmount - amountPaid).clamp(0, double.infinity);
  WaterBillModel copyWith({double? amountPaid, WaterBillStatus? status}) =>
      WaterBillModel(
        id: id,
        billNumber: billNumber,
        companyId: companyId,
        branchId: branchId,
        customerId: customerId,
        customerName: customerName,
        meterNumber: meterNumber,
        billingPeriod: billingPeriod,
        previousReading: previousReading,
        currentReading: currentReading,
        consumption: consumption,
        tariffPerUnit: tariffPerUnit,
        currencyCode: currencyCode,
        tariffVersion: tariffVersion,
        currentCharge: currentCharge,
        arrearsCarriedForward: arrearsCarriedForward,
        totalAmount: totalAmount,
        amountPaid: amountPaid ?? this.amountPaid,
        status: status ?? this.status,
        createdAt: createdAt,
        dueDate: dueDate,
      );
  Map<String, dynamic> toMap() => {
    'id': id,
    'billNumber': billNumber,
    'companyId': companyId,
    'branchId': branchId,
    'customerId': customerId,
    'customerName': customerName,
    'meterNumber': meterNumber,
    'billingPeriod': billingPeriod,
    'previousReading': previousReading,
    'currentReading': currentReading,
    'consumption': consumption,
    'tariffPerUnit': tariffPerUnit,
    'currencyCode': currencyCode,
    'tariffVersion': tariffVersion,
    'currentCharge': currentCharge,
    'arrearsCarriedForward': arrearsCarriedForward,
    'totalAmount': totalAmount,
    'amountPaid': amountPaid,
    'status': status.index,
    'createdAt': createdAt.toIso8601String(),
    'dueDate': dueDate.toIso8601String(),
  };
  factory WaterBillModel.fromMap(Map<String, dynamic> m) {
    final sIdx = (m['status'] as num?)?.toInt() ?? 0;
    return WaterBillModel(
      id: (m['id'] as String?) ?? 'wbill_0',
      billNumber: (m['billNumber'] as String?) ?? 'WBILL-001',
      companyId: (m['companyId'] as String?) ?? 'biz_001',
      branchId: (m['branchId'] as String?) ?? 'br_001',
      customerId: (m['customerId'] as String?) ?? '',
      customerName: (m['customerName'] as String?) ?? '',
      meterNumber: (m['meterNumber'] as String?) ?? '',
      billingPeriod: (m['billingPeriod'] as String?) ?? '2026-11',
      previousReading: (m['previousReading'] as num?)?.toDouble() ?? 0.0,
      currentReading: (m['currentReading'] as num?)?.toDouble() ?? 0.0,
      consumption: (m['consumption'] as num?)?.toDouble() ?? 0.0,
      tariffPerUnit: (m['tariffPerUnit'] as num?)?.toDouble() ?? 400.0,
      currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
      tariffVersion: (m['tariffVersion'] as num?)?.toInt() ?? 1,
      currentCharge: (m['currentCharge'] as num?)?.toDouble() ?? 0.0,
      arrearsCarriedForward:
          (m['arrearsCarriedForward'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (m['totalAmount'] as num?)?.toDouble() ?? 0.0,
      amountPaid: (m['amountPaid'] as num?)?.toDouble() ?? 0.0,
      status: WaterBillStatus
          .values[sIdx.clamp(0, WaterBillStatus.values.length - 1)],
      createdAt: m['createdAt'] != null
          ? DateTime.tryParse(m['createdAt'] as String)
          : null,
      dueDate: m['dueDate'] != null
          ? DateTime.tryParse(m['dueDate'] as String)
          : null,
    );
  }
}

class WaterPaymentModel {
  final String id;
  final String companyId;
  final String billId;
  final String customerId;
  final double amount;
  final String currencyCode;
  final String method;
  final String reference;
  final DateTime paidAt;
  final String recordedBy;
  WaterPaymentModel({
    required this.id,
    required this.companyId,
    required this.billId,
    required this.customerId,
    required this.amount,
    required this.currencyCode,
    required this.method,
    this.reference = '',
    DateTime? paidAt,
    required this.recordedBy,
  }) : paidAt = paidAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
    'id': id,
    'companyId': companyId,
    'billId': billId,
    'customerId': customerId,
    'amount': amount,
    'currencyCode': currencyCode,
    'method': method,
    'reference': reference,
    'paidAt': paidAt.toIso8601String(),
    'recordedBy': recordedBy,
  };
}

class WaterLedgerTransaction {
  final String id;
  final String companyId;
  final String customerId;
  final DateTime date;
  final String type;
  final double amount;
  final String currencyCode;
  final String notes;
  final String createdBy;
  WaterLedgerTransaction({
    required this.id,
    required this.companyId,
    required this.customerId,
    DateTime? date,
    required this.type,
    required this.amount,
    required this.currencyCode,
    required this.notes,
    required this.createdBy,
  }) : date = date ?? DateTime.now();
}

class WaterOverdueAgingReport {
  final String currencyCode;
  final double notYetDue;
  final double days1To30;
  final double days31To60;
  final double days60Plus;
  final int overdueBillCount;

  const WaterOverdueAgingReport({
    required this.currencyCode,
    this.notYetDue = 0.0,
    this.days1To30 = 0.0,
    this.days31To60 = 0.0,
    this.days60Plus = 0.0,
    this.overdueBillCount = 0,
  });

  double get totalOverdue => days1To30 + days31To60 + days60Plus;
  double get totalReceivable => notYetDue + totalOverdue;

  factory WaterOverdueAgingReport.fromBills(
    List<WaterBillModel> bills, {
    required String currencyCode,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    var notDue = 0.0;
    var b1_30 = 0.0;
    var b31_60 = 0.0;
    var b60Plus = 0.0;
    var overdueCount = 0;

    for (final b in bills) {
      if (b.status == WaterBillStatus.paid) continue;
      final bal = b.balanceDue;
      if (bal <= 0) continue;
      final daysPastDue = now.difference(b.dueDate).inDays;
      if (daysPastDue <= 0) {
        notDue += bal;
      } else {
        overdueCount++;
        if (daysPastDue <= 30) {
          b1_30 += bal;
        } else if (daysPastDue <= 60) {
          b31_60 += bal;
        } else {
          b60Plus += bal;
        }
      }
    }

    return WaterOverdueAgingReport(
      currencyCode: currencyCode,
      notYetDue: notDue,
      days1To30: b1_30,
      days31To60: b31_60,
      days60Plus: b60Plus,
      overdueBillCount: overdueCount,
    );
  }
}

class WaterBulkReadingModel {
  final String id;
  final String businessId;
  final String zone;
  final String periodLabel;
  final double volumeM3;
  final DateTime createdAt;
  WaterBulkReadingModel({
    required this.id,
    this.businessId = '',
    required this.zone,
    required this.periodLabel,
    required this.volumeM3,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'zone': zone,
    'periodLabel': periodLabel,
    'volumeM3': volumeM3,
    'createdAt': createdAt.toIso8601String(),
  };
  factory WaterBulkReadingModel.fromMap(Map<String, dynamic> m) =>
      WaterBulkReadingModel(
        id: m['id']?.toString() ?? '',
        businessId: m['businessId']?.toString() ?? '',
        zone: m['zone']?.toString() ?? '',
        periodLabel: m['periodLabel']?.toString() ?? '',
        volumeM3: (m['volumeM3'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.tryParse(m['createdAt']?.toString() ?? ''),
      );
}
