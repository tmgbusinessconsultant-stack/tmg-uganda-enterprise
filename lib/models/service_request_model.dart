enum ServiceRequestStatus {
  newRequest,
  assigned,
  inProgress,
  waitingClient,
  completed,
  cancelled,
}

extension ServiceRequestStatusLabel on ServiceRequestStatus {
  String get label {
    switch (this) {
      case ServiceRequestStatus.newRequest:
        return 'New Request';
      case ServiceRequestStatus.assigned:
        return 'Assigned';
      case ServiceRequestStatus.inProgress:
        return 'In Progress';
      case ServiceRequestStatus.waitingClient:
        return 'Waiting Client';
      case ServiceRequestStatus.completed:
        return 'Completed';
      case ServiceRequestStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class ServiceRequestModel {
  final String id;
  final String businessId;
  final String serviceCategory;
  final String serviceTitle;
  final String clientName;
  final String clientPhone;
  final String businessDetails;
  final String currencyCode;
  final double quotedAmount;
  final ServiceRequestStatus status;
  final String adminNotes;
  final String deliverableUrl;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ServiceRequestModel({
    required this.id,
    required this.businessId,
    required this.serviceCategory,
    required this.serviceTitle,
    required this.clientName,
    required this.clientPhone,
    required this.businessDetails,
    required this.currencyCode,
    this.quotedAmount = 0,
    this.status = ServiceRequestStatus.newRequest,
    this.adminNotes = '',
    this.deliverableUrl = '',
    required this.createdAt,
    required this.updatedAt,
  });

  ServiceRequestModel copyWith({
    double? quotedAmount,
    ServiceRequestStatus? status,
    String? adminNotes,
    String? deliverableUrl,
    DateTime? updatedAt,
  }) {
    return ServiceRequestModel(
      id: id,
      businessId: businessId,
      serviceCategory: serviceCategory,
      serviceTitle: serviceTitle,
      clientName: clientName,
      clientPhone: clientPhone,
      businessDetails: businessDetails,
      currencyCode: currencyCode,
      quotedAmount: quotedAmount ?? this.quotedAmount,
      status: status ?? this.status,
      adminNotes: adminNotes ?? this.adminNotes,
      deliverableUrl: deliverableUrl ?? this.deliverableUrl,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'businessId': businessId,
        'serviceCategory': serviceCategory,
        'serviceTitle': serviceTitle,
        'clientName': clientName,
        'clientPhone': clientPhone,
        'businessDetails': businessDetails,
        'currencyCode': currencyCode,
        'quotedAmount': quotedAmount,
        'status': status.name,
        'adminNotes': adminNotes,
        'deliverableUrl': deliverableUrl,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ServiceRequestModel.fromJson(Map<String, dynamic> json) {
    final statusName = (json['status'] as String?) ?? 'newRequest';
    final parsedStatus = ServiceRequestStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => ServiceRequestStatus.newRequest,
    );
    return ServiceRequestModel(
      id: (json['id'] as String?) ?? '',
      businessId: (json['businessId'] as String?) ?? 'public',
      serviceCategory: (json['serviceCategory'] as String?) ?? 'Business Launch',
      serviceTitle: (json['serviceTitle'] as String?) ?? 'Professional Service',
      clientName: (json['clientName'] as String?) ?? '',
      clientPhone: (json['clientPhone'] as String?) ?? '',
      businessDetails: (json['businessDetails'] as String?) ?? '',
      currencyCode: (json['currencyCode'] as String?) ?? 'USD',
      quotedAmount: (json['quotedAmount'] as num?)?.toDouble() ?? 0,
      status: parsedStatus,
      adminNotes: (json['adminNotes'] as String?) ?? '',
      deliverableUrl: (json['deliverableUrl'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}