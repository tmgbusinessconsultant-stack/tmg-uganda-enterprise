class AttendanceRecordModel {
  final String id;
  final String businessId;
  final String branchId;
  final String workerId;
  final String workerName;
  final DateTime clockIn;
  DateTime? clockOut;

  AttendanceRecordModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.branchId,
    required this.workerId,
    required this.workerName,
    required this.clockIn,
    this.clockOut,
  });

  double get hoursWorked {
    final end = clockOut ?? DateTime.now();
    return (end.difference(clockIn).inMinutes / 60.0).clamp(0, 24);
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'branchId': branchId,
        'workerId': workerId,
        'workerName': workerName,
        'clockIn': clockIn.toIso8601String(),
        'clockOut': clockOut?.toIso8601String(),
      };

  factory AttendanceRecordModel.fromMap(Map<String, dynamic> m) => AttendanceRecordModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        branchId: (m['branchId'] as String?) ?? 'br_001',
        workerId: (m['workerId'] as String?) ?? '',
        workerName: (m['workerName'] as String?) ?? 'Staff',
        clockIn: m['clockIn'] != null ? DateTime.parse(m['clockIn'] as String) : DateTime.now(),
        clockOut: m['clockOut'] != null ? DateTime.tryParse(m['clockOut'] as String) : null,
      );
}

class PayslipModel {
  final String id;
  final String businessId;
  final String branchId;
  final String workerId;
  final String workerName;
  final String monthLabel;
  final double baseSalaryUGX;
  final double allowancesUGX;
  final double advancesDeductedUGX;
  final double otherDeductionsUGX;
  final String currencyCode;
  final bool isPaid;
  final DateTime createdAt;

  PayslipModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.branchId,
    required this.workerId,
    required this.workerName,
    required this.monthLabel,
    required this.baseSalaryUGX,
    this.allowancesUGX = 0,
    this.advancesDeductedUGX = 0,
    this.otherDeductionsUGX = 0,
    this.currencyCode = 'USD',
    this.isPaid = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  double get netPayUGX => (baseSalaryUGX + allowancesUGX - advancesDeductedUGX - otherDeductionsUGX).clamp(0, double.infinity);

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'branchId': branchId,
        'workerId': workerId,
        'workerName': workerName,
        'monthLabel': monthLabel,
        'baseSalaryUGX': baseSalaryUGX,
        'allowancesUGX': allowancesUGX,
        'advancesDeductedUGX': advancesDeductedUGX,
        'otherDeductionsUGX': otherDeductionsUGX,
        'currencyCode': currencyCode,
        'isPaid': isPaid,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PayslipModel.fromMap(Map<String, dynamic> m) => PayslipModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        branchId: (m['branchId'] as String?) ?? 'br_001',
        workerId: (m['workerId'] as String?) ?? '',
        workerName: (m['workerName'] as String?) ?? 'Staff',
        monthLabel: (m['monthLabel'] as String?) ?? 'Current Month',
        baseSalaryUGX: (m['baseSalaryUGX'] as num?)?.toDouble() ?? 0,
        allowancesUGX: (m['allowancesUGX'] as num?)?.toDouble() ?? 0,
        advancesDeductedUGX: (m['advancesDeductedUGX'] as num?)?.toDouble() ?? 0,
        otherDeductionsUGX: (m['otherDeductionsUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        isPaid: (m['isPaid'] as bool?) ?? true,
        createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'] as String) : null,
      );
}
