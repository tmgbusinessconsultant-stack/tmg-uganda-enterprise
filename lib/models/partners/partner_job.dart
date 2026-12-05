import 'partner_profile.dart';

enum PartnerJobCategory {
  stockDelivery,
  branchTransfer,
  customerDelivery,
  supplierRfq,
  fieldService,
  freelanceTask,
  salesCommission,
}

enum PartnerJobStatus {
  open,
  assigned,
  pickedUp,
  inTransit,
  delivered,
  pendingApproval,
  verified,
  released,
  paid,
  disputed,
  cancelled,
}

class PartnerJob {
  final String jobId;
  final String businessId;
  final String branchId;
  final PartnerJobCategory category;
  final PartnerType requiredPartnerType;
  final String title;
  final String description;
  final String pickupLocation;
  final String dropoffLocation;
  final double? pickupLat;
  final double? pickupLng;
  final double? dropoffLat;
  final double? dropoffLng;
  final double rewardAmount;
  final double platformFeePercent;
  final String currencyCode;
  final PartnerJobStatus status;
  final String? assignedPartnerId;
  final String? deliveryOtp;
  final String? proofPhotoUrl;
  final String? signatureData;
  final String? qrScanToken;
  final double? arrivalLat;
  final double? arrivalLng;
  final String? disputeReason;
  final String? approvedBy;
  final DateTime createdAt;
  final DateTime? completedAt;

  const PartnerJob({
    required this.jobId,
    required this.businessId,
    required this.branchId,
    required this.category,
    required this.requiredPartnerType,
    required this.title,
    this.description = '',
    required this.pickupLocation,
    required this.dropoffLocation,
    this.pickupLat,
    this.pickupLng,
    this.dropoffLat,
    this.dropoffLng,
    required this.rewardAmount,
    this.platformFeePercent = 0.0,
    this.currencyCode = 'QAR',
    this.status = PartnerJobStatus.open,
    this.assignedPartnerId,
    this.deliveryOtp,
    this.proofPhotoUrl,
    this.signatureData,
    this.qrScanToken,
    this.arrivalLat,
    this.arrivalLng,
    this.disputeReason,
    this.approvedBy,
    required this.createdAt,
    this.completedAt,
  });

  double get platformFeeAmount =>
      double.parse((rewardAmount * (platformFeePercent.clamp(0.0, 100.0) / 100.0)).toStringAsFixed(2));

  double get partnerPayoutAmount =>
      double.parse((rewardAmount - platformFeeAmount).toStringAsFixed(2));

  bool get hasDeliveryProof =>
      (proofPhotoUrl != null && proofPhotoUrl!.isNotEmpty) ||
      (signatureData != null && signatureData!.isNotEmpty) ||
      (qrScanToken != null && qrScanToken!.isNotEmpty) ||
      (arrivalLat != null && arrivalLng != null);

  PartnerJob copyWith({
    PartnerJobStatus? status,
    double? platformFeePercent,
    double? pickupLat,
    double? pickupLng,
    double? dropoffLat,
    double? dropoffLng,
    String? assignedPartnerId,
    String? deliveryOtp,
    String? proofPhotoUrl,
    String? signatureData,
    String? qrScanToken,
    double? arrivalLat,
    double? arrivalLng,
    String? disputeReason,
    String? approvedBy,
    DateTime? completedAt,
  }) {
    return PartnerJob(
      jobId: jobId,
      businessId: businessId,
      branchId: branchId,
      category: category,
      requiredPartnerType: requiredPartnerType,
      title: title,
      description: description,
      pickupLocation: pickupLocation,
      dropoffLocation: dropoffLocation,
      pickupLat: pickupLat ?? this.pickupLat,
      pickupLng: pickupLng ?? this.pickupLng,
      dropoffLat: dropoffLat ?? this.dropoffLat,
      dropoffLng: dropoffLng ?? this.dropoffLng,
      rewardAmount: rewardAmount,
      platformFeePercent: platformFeePercent ?? this.platformFeePercent,
      currencyCode: currencyCode,
      status: status ?? this.status,
      assignedPartnerId: assignedPartnerId ?? this.assignedPartnerId,
      deliveryOtp: deliveryOtp ?? this.deliveryOtp,
      proofPhotoUrl: proofPhotoUrl ?? this.proofPhotoUrl,
      signatureData: signatureData ?? this.signatureData,
      qrScanToken: qrScanToken ?? this.qrScanToken,
      arrivalLat: arrivalLat ?? this.arrivalLat,
      arrivalLng: arrivalLng ?? this.arrivalLng,
      disputeReason: disputeReason ?? this.disputeReason,
      approvedBy: approvedBy ?? this.approvedBy,
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'jobId': jobId,
        'businessId': businessId,
        'branchId': branchId,
        'category': category.name,
        'requiredPartnerType': requiredPartnerType.name,
        'title': title,
        'description': description,
        'pickupLocation': pickupLocation,
        'dropoffLocation': dropoffLocation,
        'pickupLat': pickupLat,
        'pickupLng': pickupLng,
        'dropoffLat': dropoffLat,
        'dropoffLng': dropoffLng,
        'rewardAmount': rewardAmount,
        'platformFeePercent': platformFeePercent,
        'platformFeeAmount': platformFeeAmount,
        'partnerPayoutAmount': partnerPayoutAmount,
        'currencyCode': currencyCode,
        'status': status.name,
        'assignedPartnerId': assignedPartnerId,
        'deliveryOtp': deliveryOtp,
        'proofPhotoUrl': proofPhotoUrl,
        'signatureData': signatureData,
        'qrScanToken': qrScanToken,
        'arrivalLat': arrivalLat,
        'arrivalLng': arrivalLng,
        'disputeReason': disputeReason,
        'approvedBy': approvedBy,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
      };

  factory PartnerJob.fromJson(Map<String, dynamic> json) {
    return PartnerJob(
      jobId: (json['jobId'] ?? '').toString(),
      businessId: (json['businessId'] ?? '').toString(),
      branchId: (json['branchId'] ?? '').toString(),
      category: PartnerJobCategory.values.firstWhere(
        (e) => e.name == (json['category'] ?? '').toString(),
        orElse: () => PartnerJobCategory.stockDelivery,
      ),
      requiredPartnerType: PartnerType.values.firstWhere(
        (e) => e.name == (json['requiredPartnerType'] ?? '').toString(),
        orElse: () => PartnerType.deliveryRider,
      ),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      pickupLocation: (json['pickupLocation'] ?? '').toString(),
      dropoffLocation: (json['dropoffLocation'] ?? '').toString(),
      pickupLat: (json['pickupLat'] as num?)?.toDouble(),
      pickupLng: (json['pickupLng'] as num?)?.toDouble(),
      dropoffLat: (json['dropoffLat'] as num?)?.toDouble(),
      dropoffLng: (json['dropoffLng'] as num?)?.toDouble(),
      rewardAmount: (json['rewardAmount'] as num?)?.toDouble() ?? 0.0,
      platformFeePercent: (json['platformFeePercent'] as num?)?.toDouble() ?? 0.0,
      currencyCode: (json['currencyCode'] ?? 'QAR').toString(),
      status: PartnerJobStatus.values.firstWhere(
        (e) => e.name == (json['status'] ?? '').toString(),
        orElse: () => PartnerJobStatus.open,
      ),
      assignedPartnerId: json['assignedPartnerId']?.toString(),
      deliveryOtp: json['deliveryOtp']?.toString(),
      proofPhotoUrl: json['proofPhotoUrl']?.toString(),
      signatureData: json['signatureData']?.toString(),
      qrScanToken: json['qrScanToken']?.toString(),
      arrivalLat: (json['arrivalLat'] as num?)?.toDouble(),
      arrivalLng: (json['arrivalLng'] as num?)?.toDouble(),
      disputeReason: json['disputeReason']?.toString(),
      approvedBy: json['approvedBy']?.toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
      completedAt: json['completedAt'] != null ? DateTime.tryParse(json['completedAt'].toString()) : null,
    );
  }
}