class SaccoMemberModel {
  final String id;
  final String businessId;
  final String memberNumber;
  final String fullName;
  final String phone;
  final String nin;
  double shareCapitalUGX;
  double savingsBalanceUGX;
  final String currencyCode;
  final DateTime joinedAt;

  SaccoMemberModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.memberNumber,
    required this.fullName,
    this.phone = '',
    this.nin = '',
    this.shareCapitalUGX = 0,
    this.savingsBalanceUGX = 0,
    this.currencyCode = 'USD',
    DateTime? joinedAt,
  }) : joinedAt = joinedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'memberNumber': memberNumber,
        'fullName': fullName,
        'phone': phone,
        'nin': nin,
        'shareCapitalUGX': shareCapitalUGX,
        'savingsBalanceUGX': savingsBalanceUGX,
        'currencyCode': currencyCode,
        'joinedAt': joinedAt.toIso8601String(),
      };

  factory SaccoMemberModel.fromMap(Map<String, dynamic> m) => SaccoMemberModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        memberNumber: (m['memberNumber'] as String?) ?? 'MEM-001',
        fullName: (m['fullName'] as String?) ?? 'Member',
        phone: (m['phone'] as String?) ?? '',
        nin: (m['nin'] as String?) ?? '',
        shareCapitalUGX: (m['shareCapitalUGX'] as num?)?.toDouble() ?? 0,
        savingsBalanceUGX: (m['savingsBalanceUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        joinedAt: m['joinedAt'] != null ? DateTime.tryParse(m['joinedAt'] as String) : null,
      );
}

class SaccoLoanModel {
  final String id;
  final String businessId;
  final String memberId;
  final String memberName;
  final double principalUGX;
  final String currencyCode;
  final double interestRatePercent;
  final int durationMonths;
  double amountRepaidUGX;
  final DateTime issuedAt;
  final DateTime dueDate;

  SaccoLoanModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.memberId,
    required this.memberName,
    required this.principalUGX,
    this.currencyCode = 'USD',
    this.interestRatePercent = 10.0,
    this.durationMonths = 3,
    this.amountRepaidUGX = 0,
    DateTime? issuedAt,
    DateTime? dueDate,
  })  : issuedAt = issuedAt ?? DateTime.now(),
        dueDate = dueDate ?? DateTime.now().add(Duration(days: 30 * durationMonths));

  double get totalPayableUGX => principalUGX * (1 + (interestRatePercent / 100.0));
  double get balanceRemainingUGX => (totalPayableUGX - amountRepaidUGX).clamp(0, double.infinity);
  bool get isFullyPaid => balanceRemainingUGX <= 0.01;
  bool get isOverdue => !isFullyPaid && DateTime.now().isAfter(dueDate);

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'memberId': memberId,
        'memberName': memberName,
        'principalUGX': principalUGX,
        'currencyCode': currencyCode,
        'interestRatePercent': interestRatePercent,
        'durationMonths': durationMonths,
        'amountRepaidUGX': amountRepaidUGX,
        'issuedAt': issuedAt.toIso8601String(),
        'dueDate': dueDate.toIso8601String(),
      };

  factory SaccoLoanModel.fromMap(Map<String, dynamic> m) => SaccoLoanModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        memberId: (m['memberId'] as String?) ?? '',
        memberName: (m['memberName'] as String?) ?? 'Member',
        principalUGX: (m['principalUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        interestRatePercent: (m['interestRatePercent'] as num?)?.toDouble() ?? 10.0,
        durationMonths: (m['durationMonths'] as num?)?.toInt() ?? 3,
        amountRepaidUGX: (m['amountRepaidUGX'] as num?)?.toDouble() ?? 0,
        issuedAt: m['issuedAt'] != null ? DateTime.tryParse(m['issuedAt'] as String) : null,
        dueDate: m['dueDate'] != null ? DateTime.tryParse(m['dueDate'] as String) : null,
      );
}
