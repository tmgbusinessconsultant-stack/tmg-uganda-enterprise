enum WaterRepairCategory {
  pipeBurst,
  meterFault,
  lowPressure,
  billingDispute,
  reconnection,
  newConnection,
}

extension WaterRepairCategoryX on WaterRepairCategory {
  String get label {
    switch (this) {
      case WaterRepairCategory.pipeBurst:
        return 'Pipe Burst / Leak';
      case WaterRepairCategory.meterFault:
        return 'Meter Fault / Stuck';
      case WaterRepairCategory.lowPressure:
        return 'Low Pressure / No Water';
      case WaterRepairCategory.billingDispute:
        return 'Billing Dispute';
      case WaterRepairCategory.reconnection:
        return 'Reconnection';
      case WaterRepairCategory.newConnection:
        return 'New Connection';
    }
  }
}

enum WaterRepairStatus {
  open,
  assigned,
  inProgress,
  resolved,
  closed,
}

extension WaterRepairStatusX on WaterRepairStatus {
  String get label {
    switch (this) {
      case WaterRepairStatus.open:
        return 'Open';
      case WaterRepairStatus.assigned:
        return 'Assigned';
      case WaterRepairStatus.inProgress:
        return 'In Progress';
      case WaterRepairStatus.resolved:
        return 'Resolved';
      case WaterRepairStatus.closed:
        return 'Closed';
    }
  }
}

class WaterRepairTicket {
  final String id;
  final String ticketNumber;
  final String companyId;
  final String branchId;
  final String customerId;
  final String customerName;
  final String meterNumber;
  final String zoneName;
  final WaterRepairCategory category;
  final String description;
  final String assignedTechnician;
  final double materialsCost;
  final String currencyCode;
  final WaterRepairStatus status;
  final String resolutionNotes;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  WaterRepairTicket({
    required this.id,
    required this.ticketNumber,
    required this.companyId,
    required this.branchId,
    required this.customerId,
    required this.customerName,
    required this.meterNumber,
    this.zoneName = 'General Zone',
    this.category = WaterRepairCategory.pipeBurst,
    required this.description,
    this.assignedTechnician = '',
    this.materialsCost = 0.0,
    this.currencyCode = 'USD',
    this.status = WaterRepairStatus.open,
    this.resolutionNotes = '',
    DateTime? createdAt,
    this.resolvedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  WaterRepairTicket copyWith({
    String? assignedTechnician,
    double? materialsCost,
    WaterRepairStatus? status,
    String? resolutionNotes,
    DateTime? resolvedAt,
  }) {
    return WaterRepairTicket(
      id: id,
      ticketNumber: ticketNumber,
      companyId: companyId,
      branchId: branchId,
      customerId: customerId,
      customerName: customerName,
      meterNumber: meterNumber,
      zoneName: zoneName,
      category: category,
      description: description,
      assignedTechnician: assignedTechnician ?? this.assignedTechnician,
      materialsCost: materialsCost ?? this.materialsCost,
      currencyCode: currencyCode,
      status: status ?? this.status,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
      createdAt: createdAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'ticketNumber': ticketNumber,
        'companyId': companyId,
        'branchId': branchId,
        'customerId': customerId,
        'customerName': customerName,
        'meterNumber': meterNumber,
        'zoneName': zoneName,
        'category': category.index,
        'description': description,
        'assignedTechnician': assignedTechnician,
        'materialsCost': materialsCost,
        'currencyCode': currencyCode,
        'status': status.index,
        'resolutionNotes': resolutionNotes,
        'createdAt': createdAt.toIso8601String(),
        'resolvedAt': resolvedAt?.toIso8601String(),
      };

  factory WaterRepairTicket.fromMap(Map<String, dynamic> m) {
    final cIdx = (m['category'] as num?)?.toInt() ?? 0;
    final sIdx = (m['status'] as num?)?.toInt() ?? 0;
    return WaterRepairTicket(
      id: (m['id'] as String?) ?? 'wrp_0',
      ticketNumber: (m['ticketNumber'] as String?) ?? 'WRP-001',
      companyId: (m['companyId'] as String?) ?? 'biz_001',
      branchId: (m['branchId'] as String?) ?? 'br_001',
      customerId: (m['customerId'] as String?) ?? '',
      customerName: (m['customerName'] as String?) ?? '',
      meterNumber: (m['meterNumber'] as String?) ?? '',
      zoneName: (m['zoneName'] as String?) ?? 'General Zone',
      category: WaterRepairCategory.values[cIdx.clamp(0, WaterRepairCategory.values.length - 1)],
      description: (m['description'] as String?) ?? '',
      assignedTechnician: (m['assignedTechnician'] as String?) ?? '',
      materialsCost: (m['materialsCost'] as num?)?.toDouble() ?? 0.0,
      currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
      status: WaterRepairStatus.values[sIdx.clamp(0, WaterRepairStatus.values.length - 1)],
      resolutionNotes: (m['resolutionNotes'] as String?) ?? '',
      createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'] as String) : null,
      resolvedAt: m['resolvedAt'] != null ? DateTime.tryParse(m['resolvedAt'] as String) : null,
    );
  }
}