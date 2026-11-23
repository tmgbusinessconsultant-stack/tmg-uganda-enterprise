enum BusinessProfileCategory {
  cosmetic,
  identity,
  financialControl,
}

extension BusinessProfileCategoryX on BusinessProfileCategory {
  String get label {
    switch (this) {
      case BusinessProfileCategory.cosmetic:
        return 'Cosmetic';
      case BusinessProfileCategory.identity:
        return 'Business Identity';
      case BusinessProfileCategory.financialControl:
        return 'Financial Control';
    }
  }
}

class BusinessAuditLog {
  final String id;
  final String businessId;
  final BusinessProfileCategory category;
  final String fieldName;
  final String? oldValue;
  final String? newValue;
  final DateTime changedAt;
  final String changedBy;

  BusinessAuditLog({
    required this.id,
    required this.businessId,
    this.category = BusinessProfileCategory.cosmetic,
    required this.fieldName,
    this.oldValue,
    this.newValue,
    DateTime? changedAt,
    required this.changedBy,
  }) : changedAt = changedAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'businessId': businessId,
        'category': category.index,
        'fieldName': fieldName,
        'oldValue': oldValue,
        'newValue': newValue,
        'changedAt': changedAt.toIso8601String(),
        'changedBy': changedBy,
      };

  factory BusinessAuditLog.fromMap(Map<String, dynamic> m) {
    final cIdx = (m['category'] as num?)?.toInt() ?? 0;
    return BusinessAuditLog(
      id: (m['id'] as String?) ?? 'baud_0',
      businessId: (m['businessId'] as String?) ?? 'biz_001',
      category: BusinessProfileCategory.values[cIdx.clamp(0, BusinessProfileCategory.values.length - 1)],
      fieldName: (m['fieldName'] as String?) ?? '',
      oldValue: m['oldValue'] as String?,
      newValue: m['newValue'] as String?,
      changedAt: m['changedAt'] != null ? DateTime.tryParse(m['changedAt'] as String) : null,
      changedBy: (m['changedBy'] as String?) ?? 'Owner',
    );
  }
}

String resolveCurrency(Map<String, dynamic> json, String businessCurrency) {
  final raw = json['currencyCode'] as String?;
  if (raw != null && raw.trim().isNotEmpty) {
    return raw.trim().toUpperCase();
  }
  return businessCurrency.trim().isNotEmpty ? businessCurrency.trim().toUpperCase() : 'UGX';
}
