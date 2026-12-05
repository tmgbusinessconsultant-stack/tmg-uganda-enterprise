class PartnerJobMessage {
  final String messageId;
  final String jobId;
  final String businessId;
  final String partnerId;
  final String senderRole; // 'PARTNER' | 'BUSINESS' | 'ADMIN'
  final String senderName;
  final String body;
  final String? attachmentUrl;
  final DateTime createdAt;

  const PartnerJobMessage({
    required this.messageId,
    required this.jobId,
    required this.businessId,
    required this.partnerId,
    required this.senderRole,
    required this.senderName,
    required this.body,
    this.attachmentUrl,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'messageId': messageId,
        'jobId': jobId,
        'businessId': businessId,
        'partnerId': partnerId,
        'senderRole': senderRole,
        'senderName': senderName,
        'body': body,
        'attachmentUrl': attachmentUrl,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PartnerJobMessage.fromJson(Map<String, dynamic> json) {
    return PartnerJobMessage(
      messageId: (json['messageId'] ?? '').toString(),
      jobId: (json['jobId'] ?? '').toString(),
      businessId: (json['businessId'] ?? '').toString(),
      partnerId: (json['partnerId'] ?? '').toString(),
      senderRole: (json['senderRole'] ?? 'PARTNER').toString(),
      senderName: (json['senderName'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      attachmentUrl: json['attachmentUrl']?.toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}