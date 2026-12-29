enum WaterCustomerStatus {
  pendingInstallation,
  active,
  suspended,
  overdue,
  disconnected,
  closed,
}

extension WaterCustomerStatusX on WaterCustomerStatus {
  String get label {
    switch (this) {
      case WaterCustomerStatus.pendingInstallation:
        return 'Pending Installation';
      case WaterCustomerStatus.active:
        return 'Active';
      case WaterCustomerStatus.suspended:
        return 'Suspended';
      case WaterCustomerStatus.overdue:
        return 'Overdue';
      case WaterCustomerStatus.disconnected:
        return 'Disconnected';
      case WaterCustomerStatus.closed:
        return 'Closed';
    }
  }
}

class WaterZoneModel {
  final String id;
  final String companyId;
  final String branchId;
  final String name;
  final DateTime createdAt;
  WaterZoneModel({
    required this.id,
    required this.companyId,
    required this.branchId,
    required this.name,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
    'id': id,
    'companyId': companyId,
    'branchId': branchId,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
  };
  factory WaterZoneModel.fromMap(Map<String, dynamic> m) => WaterZoneModel(
    id: (m['id'] as String?) ?? 'zone_0',
    companyId: (m['companyId'] as String?) ?? 'biz_001',
    branchId: (m['branchId'] as String?) ?? 'br_001',
    name: (m['name'] as String?) ?? 'Zone A',
    createdAt: m['createdAt'] != null
        ? DateTime.tryParse(m['createdAt'] as String)
        : null,
  );
}

class WaterCustomerModel {
  final String id;
  final String customerCode;
  final String companyId;
  final String branchId;
  final String zoneId;
  final String zoneName;
  final String fullName;
  final String phone;
  final String address;
  final String meterNumber;
  final double initialReading;
  final double? latitude;
  final double? longitude;
  final List<String> attachmentIds;
  final WaterCustomerStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  WaterCustomerModel({
    required this.id,
    required this.customerCode,
    required this.companyId,
    required this.branchId,
    this.zoneId = '',
    this.zoneName = 'General Zone',
    required this.fullName,
    required this.phone,
    this.address = '',
    required this.meterNumber,
    this.initialReading = 0.0,
    this.latitude,
    this.longitude,
    List<String>? attachmentIds,
    this.status = WaterCustomerStatus.active,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : attachmentIds = List<String>.unmodifiable(attachmentIds ?? const []),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
  WaterCustomerModel copyWith({
    String? branchId,
    String? zoneId,
    String? zoneName,
    String? fullName,
    String? phone,
    String? address,
    String? meterNumber,
    double? initialReading,
    double? latitude,
    double? longitude,
    List<String>? attachmentIds,
    WaterCustomerStatus? status,
    DateTime? updatedAt,
  }) {
    return WaterCustomerModel(
      id: id,
      customerCode: customerCode,
      companyId: companyId,
      branchId: branchId ?? this.branchId,
      zoneId: zoneId ?? this.zoneId,
      zoneName: zoneName ?? this.zoneName,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      meterNumber: meterNumber ?? this.meterNumber,
      initialReading: initialReading ?? this.initialReading,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      attachmentIds: attachmentIds ?? this.attachmentIds,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'customerCode': customerCode,
    'companyId': companyId,
    'branchId': branchId,
    'zoneId': zoneId,
    'zoneName': zoneName,
    'fullName': fullName,
    'phone': phone,
    'address': address,
    'meterNumber': meterNumber,
    'initialReading': initialReading,
    'latitude': latitude,
    'longitude': longitude,
    'attachmentIds': attachmentIds,
    'status': status.index,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
  factory WaterCustomerModel.fromMap(Map<String, dynamic> m) {
    final sIdx =
        (m['status'] as num?)?.toInt() ?? WaterCustomerStatus.active.index;
    return WaterCustomerModel(
      id: (m['id'] as String?) ?? 'wcus_0',
      customerCode: (m['customerCode'] as String?) ?? 'WAT-001',
      companyId: (m['companyId'] as String?) ?? 'biz_001',
      branchId: (m['branchId'] as String?) ?? 'br_001',
      zoneId: (m['zoneId'] as String?) ?? '',
      zoneName: (m['zoneName'] as String?) ?? 'General Zone',
      fullName: (m['fullName'] as String?) ?? '',
      phone: (m['phone'] as String?) ?? '',
      address: (m['address'] as String?) ?? '',
      meterNumber: (m['meterNumber'] as String?) ?? '',
      initialReading: (m['initialReading'] as num?)?.toDouble() ?? 0.0,
      latitude: (m['latitude'] as num?)?.toDouble(),
      longitude: (m['longitude'] as num?)?.toDouble(),
      attachmentIds:
          (m['attachmentIds'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      status: WaterCustomerStatus
          .values[sIdx.clamp(0, WaterCustomerStatus.values.length - 1)],
      createdAt: m['createdAt'] != null
          ? DateTime.tryParse(m['createdAt'] as String)
          : null,
      updatedAt: m['updatedAt'] != null
          ? DateTime.tryParse(m['updatedAt'] as String)
          : null,
    );
  }
}
