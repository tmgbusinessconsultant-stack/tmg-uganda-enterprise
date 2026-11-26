import 'dart:convert';

enum TmgDomainEventType {
  saleCreated('SALE_CREATED'),
  saleRefunded('SALE_REFUNDED'),
  invoicePaid('INVOICE_PAID'),
  loanDisbursed('LOAN_DISBURSED'),
  payrollProcessed('PAYROLL_PROCESSED'),
  stockAdjusted('STOCK_ADJUSTED'),
  documentSigned('DOCUMENT_SIGNED'),
  deviceRevoked('DEVICE_REVOKED');

  final String code;
  const TmgDomainEventType(this.code);
}

class LedgerJournalLine {
  final String accountCode;
  final String accountName;
  final int debitMinor;
  final int creditMinor;

  const LedgerJournalLine({
    required this.accountCode,
    required this.accountName,
    this.debitMinor = 0,
    this.creditMinor = 0,
  });

  Map<String, dynamic> toJson() => {
        'accountCode': accountCode,
        'accountName': accountName,
        'debitMinor': debitMinor,
        'creditMinor': creditMinor,
      };

  factory LedgerJournalLine.fromJson(Map<String, dynamic> json) => LedgerJournalLine(
        accountCode: json['accountCode']?.toString() ?? '',
        accountName: json['accountName']?.toString() ?? '',
        debitMinor: (json['debitMinor'] as num?)?.toInt() ?? 0,
        creditMinor: (json['creditMinor'] as num?)?.toInt() ?? 0,
      );
}

class DomainEvent {
  final String eventId;
  final String businessId;
  final String branchId;
  final String actorUid;
  final String actorRole;
  final String deviceId;
  final String eventType;
  final String currencyCode;
  final int totalAmountMinor;
  final List<LedgerJournalLine> journalLines;
  final Map<String, dynamic> payload;
  final DateTime occurredAtUtc;
  final bool syncedToCloud;

  const DomainEvent({
    required this.eventId,
    required this.businessId,
    required this.branchId,
    required this.actorUid,
    required this.actorRole,
    required this.deviceId,
    required this.eventType,
    required this.currencyCode,
    required this.totalAmountMinor,
    this.journalLines = const [],
    this.payload = const {},
    required this.occurredAtUtc,
    this.syncedToCloud = false,
  });

  /// Verifies IFRS double-entry integrity: sum(debits) == sum(credits)
  bool get isDoubleEntryBalanced {
    if (journalLines.isEmpty) return true;
    int totalDebit = 0;
    int totalCredit = 0;
    for (final line in journalLines) {
      totalDebit += line.debitMinor;
      totalCredit += line.creditMinor;
    }
    return totalDebit == totalCredit;
  }

  Map<String, dynamic> toJson() => {
        'eventId': eventId,
        'businessId': businessId,
        'branchId': branchId,
        'actorUid': actorUid,
        'actorRole': actorRole,
        'deviceId': deviceId,
        'eventType': eventType,
        'currencyCode': currencyCode,
        'totalAmountMinor': totalAmountMinor,
        'journalLines': journalLines.map((e) => e.toJson()).toList(),
        'payload': payload,
        'occurredAtUtc': occurredAtUtc.toUtc().toIso8601String(),
        'syncedToCloud': syncedToCloud,
      };

  factory DomainEvent.fromJson(Map<String, dynamic> json) => DomainEvent(
        eventId: json['eventId']?.toString() ?? '',
        businessId: json['businessId']?.toString() ?? '',
        branchId: json['branchId']?.toString() ?? 'ALL',
        actorUid: json['actorUid']?.toString() ?? '',
        actorRole: json['actorRole']?.toString() ?? 'CASHIER',
        deviceId: json['deviceId']?.toString() ?? '',
        eventType: json['eventType']?.toString() ?? '',
        currencyCode: json['currencyCode']?.toString() ?? 'USD',
        totalAmountMinor: (json['totalAmountMinor'] as num?)?.toInt() ?? 0,
        journalLines: (json['journalLines'] as List<dynamic>? ?? [])
            .map((e) => LedgerJournalLine.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        payload: Map<String, dynamic>.from(json['payload'] as Map? ?? {}),
        occurredAtUtc: DateTime.tryParse(json['occurredAtUtc']?.toString() ?? '') ?? DateTime.now().toUtc(),
        syncedToCloud: json['syncedToCloud'] == true,
      );

  String toRawJson() => jsonEncode(toJson());
}
