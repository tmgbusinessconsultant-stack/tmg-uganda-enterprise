enum DayStatus { greenOpen, greyClosedValid, redMissingOrCheated }

class DailyRecordModel {
  final String id;
  final String businessId;
  final String branchId;
  final DateTime date;
  final double totalSalesUGX;
  final double totalExpensesUGX;
  final String currencyCode;
  final bool isClosedDay;
  final String? closedReason;
  final DateTime? closedPressedAt;
  final String recordedByWorkerName;

  DailyRecordModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.branchId,
    required this.date,
    required this.totalSalesUGX,
    required this.totalExpensesUGX,
    this.currencyCode = 'USD',
    this.isClosedDay = false,
    this.closedReason,
    this.closedPressedAt,
    required this.recordedByWorkerName,
  });

  double get netProfitUGX => totalSalesUGX - totalExpensesUGX;

  DayStatus get computedStatus {
    if (!isClosedDay && totalSalesUGX > 0) return DayStatus.greenOpen;
    if (isClosedDay) {
      final hasReason = closedReason != null && closedReason!.trim().isNotEmpty;
      if (hasReason) return DayStatus.greyClosedValid;
      if (closedPressedAt != null &&
          DateTime.now().difference(closedPressedAt!).inHours >= 24) {
        return DayStatus.redMissingOrCheated;
      }
    }
    return DayStatus.redMissingOrCheated;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'branchId': branchId,
        'date': date.toIso8601String(),
        'totalSalesUGX': totalSalesUGX,
        'totalExpensesUGX': totalExpensesUGX,
        'currencyCode': currencyCode,
        'isClosedDay': isClosedDay,
        'closedReason': closedReason,
        'closedPressedAt': closedPressedAt?.toIso8601String(),
        'recordedByWorkerName': recordedByWorkerName,
      };

  factory DailyRecordModel.fromMap(Map<String, dynamic> m) => DailyRecordModel(
        id: (m['id'] as String?) ?? 'dr_0',
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        branchId: (m['branchId'] as String?) ?? 'br_001',
        date: m['date'] != null ? (DateTime.tryParse(m['date'] as String) ?? DateTime.now()) : DateTime.now(),
        totalSalesUGX: (m['totalSalesUGX'] as num?)?.toDouble() ?? 0,
        totalExpensesUGX: (m['totalExpensesUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        isClosedDay: (m['isClosedDay'] as bool?) ?? false,
        closedReason: m['closedReason'] as String?,
        closedPressedAt: m['closedPressedAt'] != null ? DateTime.tryParse(m['closedPressedAt'] as String) : null,
        recordedByWorkerName: (m['recordedByWorkerName'] as String?) ?? 'Worker',
      );
}
