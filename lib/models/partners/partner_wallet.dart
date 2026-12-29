class PartnerWalletTransaction {
  final String txId;
  final String partnerId;
  final String? jobId;
  final String? withdrawalRequestId;
  final String sourceCategory;
  final double amount;
  final String currencyCode;
  final String status;
  final DateTime timestamp;

  const PartnerWalletTransaction({
    required this.txId,
    required this.partnerId,
    this.jobId,
    this.withdrawalRequestId,
    required this.sourceCategory,
    required this.amount,
    required this.currencyCode,
    this.status = 'AVAILABLE',
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'txId': txId,
    'partnerId': partnerId,
    'jobId': jobId,
    'withdrawalRequestId': withdrawalRequestId,
    'sourceCategory': sourceCategory,
    'amount': amount,
    'currencyCode': currencyCode,
    'status': status,
    'timestamp': timestamp.toIso8601String(),
  };

  factory PartnerWalletTransaction.fromJson(Map<String, dynamic> json) =>
      PartnerWalletTransaction(
        txId: (json['txId'] ?? '').toString(),
        partnerId: (json['partnerId'] ?? '').toString(),
        jobId: json['jobId']?.toString(),
        withdrawalRequestId: json['withdrawalRequestId']?.toString(),
        sourceCategory: (json['sourceCategory'] ?? 'Delivery').toString(),
        amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
        currencyCode: (json['currencyCode'] ?? 'QAR').toString(),
        status: (json['status'] ?? 'AVAILABLE').toString(),
        timestamp:
            DateTime.tryParse((json['timestamp'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class PartnerWallet {
  final String partnerId;
  final String currencyCode;
  final double availableBalance;
  final double pendingPayouts;
  final double lifetimeEarnings;
  final List<PartnerWalletTransaction> transactions;

  const PartnerWallet({
    required this.partnerId,
    this.currencyCode = 'QAR',
    this.availableBalance = 0.0,
    this.pendingPayouts = 0.0,
    this.lifetimeEarnings = 0.0,
    this.transactions = const [],
  });

  PartnerWallet holdEscrowPayout({
    required String jobId,
    required String sourceCategory,
    required double amount,
  }) {
    final tx = PartnerWalletTransaction(
      txId: 'ptx_${DateTime.now().microsecondsSinceEpoch}',
      partnerId: partnerId,
      jobId: jobId,
      sourceCategory: sourceCategory,
      amount: amount,
      currencyCode: currencyCode,
      status: 'ESCROW_PENDING',
      timestamp: DateTime.now(),
    );
    return PartnerWallet(
      partnerId: partnerId,
      currencyCode: currencyCode,
      availableBalance: availableBalance,
      pendingPayouts: double.parse(
        (pendingPayouts + amount).toStringAsFixed(2),
      ),
      lifetimeEarnings: lifetimeEarnings,
      transactions: [tx, ...transactions],
    );
  }

  PartnerWallet releaseEscrowPayout({
    required String jobId,
    required String sourceCategory,
    required double amount,
  }) {
    final nextPending = (pendingPayouts - amount).clamp(0.0, double.infinity);
    final tx = PartnerWalletTransaction(
      txId: 'ptx_${DateTime.now().microsecondsSinceEpoch}',
      partnerId: partnerId,
      jobId: jobId,
      sourceCategory: sourceCategory,
      amount: amount,
      currencyCode: currencyCode,
      status: 'ESCROW_RELEASED',
      timestamp: DateTime.now(),
    );
    return PartnerWallet(
      partnerId: partnerId,
      currencyCode: currencyCode,
      availableBalance: double.parse(
        (availableBalance + amount).toStringAsFixed(2),
      ),
      pendingPayouts: double.parse(nextPending.toStringAsFixed(2)),
      lifetimeEarnings: double.parse(
        (lifetimeEarnings + amount).toStringAsFixed(2),
      ),
      transactions: [tx, ...transactions],
    );
  }

  PartnerWallet creditJobPayout({
    required String jobId,
    required String sourceCategory,
    required double amount,
  }) {
    final tx = PartnerWalletTransaction(
      txId: 'ptx_${DateTime.now().microsecondsSinceEpoch}',
      partnerId: partnerId,
      jobId: jobId,
      sourceCategory: sourceCategory,
      amount: amount,
      currencyCode: currencyCode,
      status: 'AVAILABLE',
      timestamp: DateTime.now(),
    );
    return PartnerWallet(
      partnerId: partnerId,
      currencyCode: currencyCode,
      availableBalance: double.parse(
        (availableBalance + amount).toStringAsFixed(2),
      ),
      pendingPayouts: pendingPayouts,
      lifetimeEarnings: double.parse(
        (lifetimeEarnings + amount).toStringAsFixed(2),
      ),
      transactions: [tx, ...transactions],
    );
  }

  PartnerWallet reserveWithdrawal({
    required String requestId,
    required String method,
    required double amount,
  }) {
    final tx = PartnerWalletTransaction(
      txId: 'ptx_${DateTime.now().microsecondsSinceEpoch}',
      partnerId: partnerId,
      withdrawalRequestId: requestId,
      sourceCategory: 'WITHDRAWAL:$method',
      amount: -amount,
      currencyCode: currencyCode,
      status: 'WITHDRAWAL_PENDING',
      timestamp: DateTime.now(),
    );
    return PartnerWallet(
      partnerId: partnerId,
      currencyCode: currencyCode,
      availableBalance: double.parse(
        (availableBalance - amount).toStringAsFixed(2),
      ),
      pendingPayouts: pendingPayouts,
      lifetimeEarnings: lifetimeEarnings,
      transactions: [tx, ...transactions],
    );
  }

  PartnerWallet refundWithdrawal({
    required String requestId,
    required double amount,
  }) {
    final tx = PartnerWalletTransaction(
      txId: 'ptx_${DateTime.now().microsecondsSinceEpoch}',
      partnerId: partnerId,
      withdrawalRequestId: requestId,
      sourceCategory: 'WITHDRAWAL_REFUND',
      amount: amount,
      currencyCode: currencyCode,
      status: 'AVAILABLE',
      timestamp: DateTime.now(),
    );
    return PartnerWallet(
      partnerId: partnerId,
      currencyCode: currencyCode,
      availableBalance: double.parse(
        (availableBalance + amount).toStringAsFixed(2),
      ),
      pendingPayouts: pendingPayouts,
      lifetimeEarnings: lifetimeEarnings,
      transactions: [tx, ...transactions],
    );
  }

  Map<String, dynamic> toJson() => {
    'partnerId': partnerId,
    'currencyCode': currencyCode,
    'availableBalance': availableBalance,
    'pendingPayouts': pendingPayouts,
    'lifetimeEarnings': lifetimeEarnings,
    'transactions': transactions.map((t) => t.toJson()).toList(),
  };

  factory PartnerWallet.fromJson(Map<String, dynamic> json) => PartnerWallet(
    partnerId: (json['partnerId'] ?? '').toString(),
    currencyCode: (json['currencyCode'] ?? 'QAR').toString(),
    availableBalance: (json['availableBalance'] as num?)?.toDouble() ?? 0.0,
    pendingPayouts: (json['pendingPayouts'] as num?)?.toDouble() ?? 0.0,
    lifetimeEarnings: (json['lifetimeEarnings'] as num?)?.toDouble() ?? 0.0,
    transactions: (json['transactions'] as List? ?? const [])
        .map(
          (e) => PartnerWalletTransaction.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList(),
  );
}
