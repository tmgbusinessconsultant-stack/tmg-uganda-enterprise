enum PartnerDisputeCategory {
  lostShipment,
  wrongItem,
  lateDelivery,
  serviceComplaint,
  fraudClaim,
}

extension PartnerDisputeCategoryX on PartnerDisputeCategory {
  String get label {
    switch (this) {
      case PartnerDisputeCategory.lostShipment:
        return 'Lost Shipment';
      case PartnerDisputeCategory.wrongItem:
        return 'Wrong Item';
      case PartnerDisputeCategory.lateDelivery:
        return 'Late Delivery';
      case PartnerDisputeCategory.serviceComplaint:
        return 'Service Complaint';
      case PartnerDisputeCategory.fraudClaim:
        return 'Fraud Claim';
    }
  }
}

enum PartnerDisputeStatus {
  open,
  investigating,
  resolvedPartnerFavored,
  resolvedBusinessFavored,
  dismissed,
}

class PartnerDispute {
  final String disputeId;
  final String jobId;
  final String partnerId;
  final String businessId;
  final PartnerDisputeCategory category;
  final String description;
  final List<String> evidenceUrls;
  final PartnerDisputeStatus status;
  final String? assignedTo;
  final String? resolutionNotes;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  const PartnerDispute({
    required this.disputeId,
    required this.jobId,
    required this.partnerId,
    required this.businessId,
    this.category = PartnerDisputeCategory.serviceComplaint,
    required this.description,
    this.evidenceUrls = const [],
    this.status = PartnerDisputeStatus.open,
    this.assignedTo,
    this.resolutionNotes,
    required this.createdAt,
    this.resolvedAt,
  });

  bool get isOpen =>
      status == PartnerDisputeStatus.open ||
      status == PartnerDisputeStatus.investigating;

  PartnerDispute copyWith({
    PartnerDisputeStatus? status,
    String? assignedTo,
    String? resolutionNotes,
    DateTime? resolvedAt,
    List<String>? evidenceUrls,
  }) {
    return PartnerDispute(
      disputeId: disputeId,
      jobId: jobId,
      partnerId: partnerId,
      businessId: businessId,
      category: category,
      description: description,
      evidenceUrls: evidenceUrls ?? this.evidenceUrls,
      status: status ?? this.status,
      assignedTo: assignedTo ?? this.assignedTo,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
      createdAt: createdAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'disputeId': disputeId,
    'jobId': jobId,
    'partnerId': partnerId,
    'businessId': businessId,
    'category': category.name,
    'description': description,
    'evidenceUrls': evidenceUrls,
    'status': status.name,
    'assignedTo': assignedTo,
    'resolutionNotes': resolutionNotes,
    'createdAt': createdAt.toIso8601String(),
    'resolvedAt': resolvedAt?.toIso8601String(),
  };

  factory PartnerDispute.fromJson(Map<String, dynamic> json) {
    final catName =
        (json['category'] ?? PartnerDisputeCategory.serviceComplaint.name)
            .toString();
    final stName = (json['status'] ?? PartnerDisputeStatus.open.name)
        .toString();
    return PartnerDispute(
      disputeId: (json['disputeId'] ?? '').toString(),
      jobId: (json['jobId'] ?? '').toString(),
      partnerId: (json['partnerId'] ?? '').toString(),
      businessId: (json['businessId'] ?? '').toString(),
      category: PartnerDisputeCategory.values.firstWhere(
        (e) => e.name == catName,
        orElse: () => PartnerDisputeCategory.serviceComplaint,
      ),
      description: (json['description'] ?? '').toString(),
      evidenceUrls: (json['evidenceUrls'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      status: PartnerDisputeStatus.values.firstWhere(
        (e) => e.name == stName,
        orElse: () => PartnerDisputeStatus.open,
      ),
      assignedTo: json['assignedTo']?.toString(),
      resolutionNotes: json['resolutionNotes']?.toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      resolvedAt: json['resolvedAt'] != null
          ? DateTime.tryParse(json['resolvedAt'].toString())
          : null,
    );
  }
}
