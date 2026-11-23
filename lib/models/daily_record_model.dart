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
    this.currencyCode = 'UGX',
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
}
