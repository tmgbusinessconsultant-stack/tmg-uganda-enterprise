class PartnerReview {
  final String reviewId;
  final String partnerId;
  final String jobId;
  final String businessId;
  final double rating;
  final String comment;
  final String reviewedBy;
  final DateTime createdAt;

  const PartnerReview({
    required this.reviewId,
    required this.partnerId,
    required this.jobId,
    required this.businessId,
    required this.rating,
    this.comment = '',
    required this.reviewedBy,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'reviewId': reviewId,
        'partnerId': partnerId,
        'jobId': jobId,
        'businessId': businessId,
        'rating': rating,
        'comment': comment,
        'reviewedBy': reviewedBy,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PartnerReview.fromJson(Map<String, dynamic> json) => PartnerReview(
        reviewId: (json['reviewId'] ?? '').toString(),
        partnerId: (json['partnerId'] ?? '').toString(),
        jobId: (json['jobId'] ?? '').toString(),
        businessId: (json['businessId'] ?? '').toString(),
        rating: ((json['rating'] as num?)?.toDouble() ?? 5.0).clamp(1.0, 5.0),
        comment: (json['comment'] ?? '').toString(),
        reviewedBy: (json['reviewedBy'] ?? 'Business Client').toString(),
        createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
      );
}