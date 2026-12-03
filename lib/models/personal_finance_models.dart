class PersonalWallet {
  final String id;
  final String userId;
  final String name;
  final String type; // Cash, Bank, MobileMoney, Savings, Card
  final String currencyCode;
  final double balance;
  final DateTime createdAt;

  PersonalWallet({
    required this.id,
    required this.userId,
    required this.name,
    this.type = 'Cash',
    this.currencyCode = 'USD',
    this.balance = 0.0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  PersonalWallet copyWith({
    String? name,
    String? type,
    String? currencyCode,
    double? balance,
  }) {
    return PersonalWallet(
      id: id,
      userId: userId,
      name: name ?? this.name,
      type: type ?? this.type,
      currencyCode: currencyCode ?? this.currencyCode,
      balance: balance ?? this.balance,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'name': name,
        'type': type,
        'currencyCode': currencyCode,
        'balance': balance,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PersonalWallet.fromMap(Map<String, dynamic> m) => PersonalWallet(
        id: (m['id'] as String?) ?? '',
        userId: (m['userId'] as String?) ?? 'local_user',
        name: (m['name'] as String?) ?? 'Main Wallet',
        type: (m['type'] as String?) ?? 'Cash',
        currencyCode: (m['currencyCode'] as String?) ?? 'USD',
        balance: (m['balance'] as num?)?.toDouble() ?? 0.0,
        createdAt: m['createdAt'] != null
            ? DateTime.tryParse(m['createdAt'] as String)
            : null,
      );
}

class PersonalTransaction {
  final String id;
  final String userId;
  final String walletId;
  final String type; // income, expense, transfer
  final String category;
  final double amount;
  final String currencyCode;
  final String note;
  final DateTime occurredAt;

  PersonalTransaction({
    required this.id,
    required this.userId,
    required this.walletId,
    required this.type,
    this.category = 'General',
    required this.amount,
    this.currencyCode = 'USD',
    this.note = '',
    DateTime? occurredAt,
  }) : occurredAt = occurredAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'walletId': walletId,
        'type': type,
        'category': category,
        'amount': amount,
        'currencyCode': currencyCode,
        'note': note,
        'occurredAt': occurredAt.toIso8601String(),
      };

  factory PersonalTransaction.fromMap(Map<String, dynamic> m) =>
      PersonalTransaction(
        id: (m['id'] as String?) ?? '',
        userId: (m['userId'] as String?) ?? 'local_user',
        walletId: (m['walletId'] as String?) ?? '',
        type: (m['type'] as String?) ?? 'expense',
        category: (m['category'] as String?) ?? 'General',
        amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
        currencyCode: (m['currencyCode'] as String?) ?? 'USD',
        note: (m['note'] as String?) ?? '',
        occurredAt: m['occurredAt'] != null
            ? DateTime.tryParse(m['occurredAt'] as String)
            : null,
      );
}

class PersonalGoal {
  final String id;
  final String userId;
  final String title;
  final double targetAmount;
  final double savedAmount;
  final String currencyCode;
  final DateTime? targetDate;

  PersonalGoal({
    required this.id,
    required this.userId,
    required this.title,
    required this.targetAmount,
    this.savedAmount = 0.0,
    this.currencyCode = 'USD',
    this.targetDate,
  });

  double get progressRatio =>
      targetAmount <= 0 ? 0.0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  PersonalGoal copyWith({
    String? title,
    double? targetAmount,
    double? savedAmount,
    String? currencyCode,
    DateTime? targetDate,
  }) {
    return PersonalGoal(
      id: id,
      userId: userId,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      currencyCode: currencyCode ?? this.currencyCode,
      targetDate: targetDate ?? this.targetDate,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'title': title,
        'targetAmount': targetAmount,
        'savedAmount': savedAmount,
        'currencyCode': currencyCode,
        'targetDate': targetDate?.toIso8601String(),
      };

  factory PersonalGoal.fromMap(Map<String, dynamic> m) => PersonalGoal(
        id: (m['id'] as String?) ?? '',
        userId: (m['userId'] as String?) ?? 'local_user',
        title: (m['title'] as String?) ?? 'Goal',
        targetAmount: (m['targetAmount'] as num?)?.toDouble() ?? 0.0,
        savedAmount: (m['savedAmount'] as num?)?.toDouble() ?? 0.0,
        currencyCode: (m['currencyCode'] as String?) ?? 'USD',
        targetDate: m['targetDate'] != null
            ? DateTime.tryParse(m['targetDate'] as String)
            : null,
      );
}

class PersonalDebt {
  final String id;
  final String userId;
  final String counterparty;
  final String direction; // owed_by_me, owed_to_me
  final double principalAmount;
  final double remainingAmount;
  final String currencyCode;
  final DateTime? dueDate;

  PersonalDebt({
    required this.id,
    required this.userId,
    required this.counterparty,
    this.direction = 'owed_by_me',
    required this.principalAmount,
    double? remainingAmount,
    this.currencyCode = 'USD',
    this.dueDate,
  }) : remainingAmount = remainingAmount ?? principalAmount;

  PersonalDebt copyWith({
    String? counterparty,
    String? direction,
    double? principalAmount,
    double? remainingAmount,
    String? currencyCode,
    DateTime? dueDate,
  }) {
    return PersonalDebt(
      id: id,
      userId: userId,
      counterparty: counterparty ?? this.counterparty,
      direction: direction ?? this.direction,
      principalAmount: principalAmount ?? this.principalAmount,
      remainingAmount: remainingAmount ?? this.remainingAmount,
      currencyCode: currencyCode ?? this.currencyCode,
      dueDate: dueDate ?? this.dueDate,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'counterparty': counterparty,
        'direction': direction,
        'principalAmount': principalAmount,
        'remainingAmount': remainingAmount,
        'currencyCode': currencyCode,
        'dueDate': dueDate?.toIso8601String(),
      };

  factory PersonalDebt.fromMap(Map<String, dynamic> m) => PersonalDebt(
        id: (m['id'] as String?) ?? '',
        userId: (m['userId'] as String?) ?? 'local_user',
        counterparty: (m['counterparty'] as String?) ?? 'Contact',
        direction: (m['direction'] as String?) ?? 'owed_by_me',
        principalAmount: (m['principalAmount'] as num?)?.toDouble() ?? 0.0,
        remainingAmount: (m['remainingAmount'] as num?)?.toDouble(),
        currencyCode: (m['currencyCode'] as String?) ?? 'USD',
        dueDate: m['dueDate'] != null
            ? DateTime.tryParse(m['dueDate'] as String)
            : null,
      );
}

class TmgVaultDocument {
  final String id;
  final String ownerId; // userId for personal scope, businessId for business scope
  final String scope; // personal, business
  final String? tenantId;
  final String? spaceId;
  final String? departmentId;
  final double? amountUsd;
  final String classification; // public, internal, confidential, restricted
  final String title;
  final String folder;
  final String mimeType;
  final int fileSizeBytes;
  final bool isScannedOcr;
  final String extractedText;
  final List<String> tags;
  final bool isFavorite;
  final bool isSigned;
  final String workflowStatus; // none, pending_approval, approved, archived
  final DateTime createdAt;
  final DateTime updatedAt;

  TmgVaultDocument({
    required this.id,
    required this.ownerId,
    this.scope = 'personal',
    this.tenantId,
    this.spaceId,
    this.departmentId,
    this.amountUsd,
    this.classification = 'internal',
    required this.title,
    this.folder = 'General',
    this.mimeType = 'application/pdf',
    this.fileSizeBytes = 0,
    this.isScannedOcr = false,
    this.extractedText = '',
    List<String>? tags,
    this.isFavorite = false,
    this.isSigned = false,
    this.workflowStatus = 'none',
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : tags = tags ?? const [],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  TmgVaultDocument copyWith({
    String? tenantId,
    String? spaceId,
    String? departmentId,
    double? amountUsd,
    String? classification,
    String? title,
    String? folder,
    String? mimeType,
    int? fileSizeBytes,
    bool? isScannedOcr,
    String? extractedText,
    List<String>? tags,
    bool? isFavorite,
    bool? isSigned,
    String? workflowStatus,
    DateTime? updatedAt,
  }) {
    return TmgVaultDocument(
      id: id,
      ownerId: ownerId,
      scope: scope,
      tenantId: tenantId ?? this.tenantId,
      spaceId: spaceId ?? this.spaceId,
      departmentId: departmentId ?? this.departmentId,
      amountUsd: amountUsd ?? this.amountUsd,
      classification: classification ?? this.classification,
      title: title ?? this.title,
      folder: folder ?? this.folder,
      mimeType: mimeType ?? this.mimeType,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      isScannedOcr: isScannedOcr ?? this.isScannedOcr,
      extractedText: extractedText ?? this.extractedText,
      tags: tags ?? this.tags,
      isFavorite: isFavorite ?? this.isFavorite,
      isSigned: isSigned ?? this.isSigned,
      workflowStatus: workflowStatus ?? this.workflowStatus,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'ownerId': ownerId,
        'scope': scope,
        'tenantId': tenantId,
        'spaceId': spaceId,
        'departmentId': departmentId,
        'amountUsd': amountUsd,
        'classification': classification,
        'title': title,
        'folder': folder,
        'mimeType': mimeType,
        'fileSizeBytes': fileSizeBytes,
        'isScannedOcr': isScannedOcr,
        'extractedText': extractedText,
        'tags': tags,
        'isFavorite': isFavorite,
        'isSigned': isSigned,
        'workflowStatus': workflowStatus,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory TmgVaultDocument.fromMap(Map<String, dynamic> m) => TmgVaultDocument(
        id: (m['id'] as String?) ?? '',
        ownerId: (m['ownerId'] as String?) ?? 'local_user',
        scope: (m['scope'] as String?) ?? 'personal',
        tenantId: m['tenantId'] as String?,
        spaceId: m['spaceId'] as String?,
        departmentId: m['departmentId'] as String?,
        amountUsd: (m['amountUsd'] as num?)?.toDouble(),
        classification: (m['classification'] as String?) ?? 'internal',
        title: (m['title'] as String?) ?? 'Untitled Document',
        folder: (m['folder'] as String?) ?? 'General',
        mimeType: (m['mimeType'] as String?) ?? 'application/pdf',
        fileSizeBytes: (m['fileSizeBytes'] as num?)?.toInt() ?? 0,
        isScannedOcr: (m['isScannedOcr'] as bool?) ?? false,
        extractedText: (m['extractedText'] as String?) ?? '',
        tags: (m['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        isFavorite: (m['isFavorite'] as bool?) ?? false,
        isSigned: (m['isSigned'] as bool?) ?? false,
        workflowStatus: (m['workflowStatus'] as String?) ?? 'none',
        createdAt: m['createdAt'] != null
            ? DateTime.tryParse(m['createdAt'] as String)
            : null,
        updatedAt: m['updatedAt'] != null
            ? DateTime.tryParse(m['updatedAt'] as String)
            : null,
      );
}
