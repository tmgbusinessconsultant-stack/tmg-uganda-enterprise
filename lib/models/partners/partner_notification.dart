class PartnerNotification {
  final String notificationId;
  final String recipientId;
  final String recipientRole; // 'PARTNER' | 'BUSINESS' | 'ADMIN'
  final String? jobId;
  final String type; // 'JOB_POSTED' | 'JOB_ACCEPTED' | 'PROOF_SUBMITTED' | 'ESCROW_RELEASED' | 'DISPUTE' | 'PAYOUT'
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  const PartnerNotification({
    required this.notificationId,
    required this.recipientId,
    required this.recipientRole,
    this.jobId,
    required this.type,
    required this.title,
    required this.body,
    this.isRead = false,
    required this.createdAt,
  });

  PartnerNotification copyWith({bool? isRead}) {
    return PartnerNotification(
      notificationId: notificationId,
      recipientId: recipientId,
      recipientRole: recipientRole,
      jobId: jobId,
      type: type,
      title: title,
      body: body,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'notificationId': notificationId,
        'recipientId': recipientId,
        'recipientRole': recipientRole,
        'jobId': jobId,
        'type': type,
        'title': title,
        'body': body,
        'isRead': isRead,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PartnerNotification.fromJson(Map<String, dynamic> json) {
    return PartnerNotification(
      notificationId: (json['notificationId'] ?? '').toString(),
      recipientId: (json['recipientId'] ?? '').toString(),
      recipientRole: (json['recipientRole'] ?? 'PARTNER').toString(),
      jobId: json['jobId']?.toString(),
      type: (json['type'] ?? 'INFO').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      isRead: (json['isRead'] as bool?) ?? false,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}