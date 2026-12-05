enum PartnerWithdrawalStatus {
  pending,
  approved,
  paid,
  rejected,
  cancelled,
}

class PartnerWithdrawalRequest {
  final String requestId;
  final String partnerId;
  final String partnerName;
  final double amount;
  final String currencyCode;
  final String payoutMethod;
  final String payoutAccount;
  final PartnerWithdrawalStatus status;
  final String? referenceCode;
  final String? processedBy;
  final String? rejectionReason;
  final DateTime requestedAt;
  final DateTime? paidAt;

  const PartnerWithdrawalRequest({
    required this.requestId,
    required this.partnerId,
    required this.partnerName,
    required this.amount,
    this.currencyCode = 'QAR',
    required this.payoutMethod,
    required this.payoutAccount,
    this.status = PartnerWithdrawalStatus.pending,
    this.referenceCode,
    this.processedBy,
    this.rejectionReason,
    required this.requestedAt,
    this.paidAt,
  });

  PartnerWithdrawalRequest copyWith({
    PartnerWithdrawalStatus? status,
    String? referenceCode,
    String? processedBy,
    String? rejectionReason,
    DateTime? paidAt,
  }) {
    return PartnerWithdrawalRequest(
      requestId: requestId,
      partnerId: partnerId,
      partnerName: partnerName,
      amount: amount,
      currencyCode: currencyCode,
      payoutMethod: payoutMethod,
      payoutAccount: payoutAccount,
      status: status ?? this.status,
      referenceCode: referenceCode ?? this.referenceCode,
      processedBy: processedBy ?? this.processedBy,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      requestedAt: requestedAt,
      paidAt: paidAt ?? this.paidAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'requestId': requestId,
        'partnerId': partnerId,
        'partnerName': partnerName,
        'amount': amount,
        'currencyCode': currencyCode,
        'payoutMethod': payoutMethod,
        'payoutAccount': payoutAccount,
        'status': status.name,
        'referenceCode': referenceCode,
        'processedBy': processedBy,
        'rejectionReason': rejectionReason,
        'requestedAt': requestedAt.toIso8601String(),
        'paidAt': paidAt?.toIso8601String(),
      };

  factory PartnerWithdrawalRequest.fromJson(Map<String, dynamic> json) {
    final statusName = (json['status'] ?? PartnerWithdrawalStatus.pending.name).toString();
    return PartnerWithdrawalRequest(
      requestId: (json['requestId'] ?? '').toString(),
      partnerId: (json['partnerId'] ?? '').toString(),
      partnerName: (json['partnerName'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currencyCode: (json['currencyCode'] ?? 'QAR').toString(),
      payoutMethod: (json['payoutMethod'] ?? 'Mobile Money').toString(),
      payoutAccount: (json['payoutAccount'] ?? '').toString(),
      status: PartnerWithdrawalStatus.values.firstWhere(
        (e) => e.name == statusName,
        orElse: () => PartnerWithdrawalStatus.pending,
      ),
      referenceCode: json['referenceCode']?.toString(),
      processedBy: json['processedBy']?.toString(),
      rejectionReason: json['rejectionReason']?.toString(),
      requestedAt: DateTime.tryParse((json['requestedAt'] ?? '').toString()) ?? DateTime.now(),
      paidAt: json['paidAt'] != null ? DateTime.tryParse(json['paidAt'].toString()) : null,
    );
  }
}