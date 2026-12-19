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
    this.deliveryState = MessageDeliveryState.pending,
    this.attachmentType = ChatAttachmentType.none,
    this.attachmentPath,
    this.attachmentBase64,
    this.attachmentName,
    this.audioDurationSec,
  });

  bool get hasAttachment => attachmentType != ChatAttachmentType.none;
}