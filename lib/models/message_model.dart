enum MessageChannel {
  bossToWorker,
  adminToBoss,
}

enum ChatAttachmentType {
  none,
  image,
  file,
  audio,
  receipt,
}

enum MessageDeliveryState {
  pending,
  sending,
  sent,
  delivered,
  read,
  failed,
}

class ChatMessageModel {
  final String id;
  final String businessId;
  final MessageChannel channel;
  final String branchId;
  final String senderUid;
  final String senderRole;
  final String senderName;
  final String text;
  final DateTime sentAt;
  final DateTime? deliveredAt;
  final DateTime? readAt;
  final MessageDeliveryState deliveryState;
  final ChatAttachmentType attachmentType;
  final String? attachmentPath;
  final String? attachmentBase64;
  final String? attachmentName;
  final int? audioDurationSec;

  ChatMessageModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.channel,
    required this.branchId,
    this.senderUid = '',
    required this.senderRole,
    required this.senderName,
    required this.text,
    required this.sentAt,
    this.deliveredAt,
    this.readAt,
    this.deliveryState = MessageDeliveryState.pending,
    this.attachmentType = ChatAttachmentType.none,
    this.attachmentPath,
    this.attachmentBase64,
    this.attachmentName,
    this.audioDurationSec,
  });

  bool get hasAttachment => attachmentType != ChatAttachmentType.none;

  ChatMessageModel copyWith({
    DateTime? deliveredAt,
    DateTime? readAt,
    MessageDeliveryState? deliveryState,
  }) {
    return ChatMessageModel(
      id: id,
      businessId: businessId,
      channel: channel,
      branchId: branchId,
      senderUid: senderUid,
      senderRole: senderRole,
      senderName: senderName,
      text: text,
      sentAt: sentAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      readAt: readAt ?? this.readAt,
      deliveryState: deliveryState ?? this.deliveryState,
      attachmentType: attachmentType,
      attachmentPath: attachmentPath,
      attachmentBase64: attachmentBase64,
      attachmentName: attachmentName,
      audioDurationSec: audioDurationSec,
    );
  }
}