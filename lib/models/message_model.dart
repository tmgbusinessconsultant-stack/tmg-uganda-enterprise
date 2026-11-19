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

class ChatMessageModel {
  final String id;
  final String businessId;
  final MessageChannel channel;
  final String branchId;
  final String senderRole;
  final String senderName;
  final String text;
  final DateTime sentAt;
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
    required this.senderRole,
    required this.senderName,
    required this.text,
    required this.sentAt,
    this.attachmentType = ChatAttachmentType.none,
    this.attachmentPath,
    this.attachmentBase64,
    this.attachmentName,
    this.audioDurationSec,
  });

  bool get hasAttachment => attachmentType != ChatAttachmentType.none;
}
