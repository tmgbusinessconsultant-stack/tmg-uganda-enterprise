class MagicLinkEmailDispatch {
  final String id;
  final String tenantId;
  final String documentId;
  final String documentTitle;
  final String recipientEmail;
  final String recipientName;
  final String reviewUrl;
  final DateTime expiresAt;
  final DateTime queuedAt;
  final String providerName;
  final String status; // 'queued', 'sent', 'failed'

  const MagicLinkEmailDispatch({
    required this.id,
    required this.tenantId,
    required this.documentId,
    required this.documentTitle,
    required this.recipientEmail,
    required this.recipientName,
    required this.reviewUrl,
    required this.expiresAt,
    required this.queuedAt,
    this.providerName = 'tmg_mail_outbox',
    this.status = 'sent',
  });
  Map<String, dynamic> toMap() => {
        'id': id,
        'tenantId': tenantId,
        'documentId': documentId,
        'documentTitle': documentTitle,
        'recipientEmail': recipientEmail,
        'recipientName': recipientName,
        'reviewUrl': reviewUrl,
        'expiresAt': expiresAt.toIso8601String(),
        'queuedAt': queuedAt.toIso8601String(),
        'providerName': providerName,
        'status': status,
      };
}

/// Pluggable mail delivery interface for SendGrid, Postmark, AWS SES, or Microsoft Graph.
abstract class MagicLinkMailProvider {
  String get providerName;
  Future<MagicLinkEmailDispatch> sendExternalReviewerInvite({
    required String tenantId,
    required String documentId,
    required String documentTitle,
    required String recipientEmail,
    required String recipientName,
    required String reviewUrl,
    required DateTime expiresAt,
  });
}

/// In-app / Outbox mail provider recording verifiable dispatch receipts for integration & offline queues.
class OutboxMagicLinkMailProvider implements MagicLinkMailProvider {
  @override
  final String providerName;
  final List<MagicLinkEmailDispatch> _dispatches = [];
  OutboxMagicLinkMailProvider({this.providerName = 'sendgrid_outbox'});
  List<MagicLinkEmailDispatch> get dispatches => List.unmodifiable(_dispatches);
  @override
  Future<MagicLinkEmailDispatch> sendExternalReviewerInvite({
    required String tenantId,
    required String documentId,
    required String documentTitle,
    required String recipientEmail,
    required String recipientName,
    required String reviewUrl,
    required DateTime expiresAt,
  }) async {
    final now = DateTime.now();
    final item = MagicLinkEmailDispatch(
      id: 'mail_${now.microsecondsSinceEpoch}_${_dispatches.length}',
      tenantId: tenantId,
      documentId: documentId,
      documentTitle: documentTitle,
      recipientEmail: recipientEmail,
      recipientName: recipientName,
      reviewUrl: reviewUrl,
      expiresAt: expiresAt,
      queuedAt: now,
      providerName: providerName,
      status: 'sent',
    );
    _dispatches.add(item);
    return item;
  }
}

class ExternalSessionTelemetry {
  final String grantId;
  final String tenantId;
  final String documentId;
  final String reviewerEmail;
  final int viewCount;
  final DateTime lastActivityAt;
  final String lastIpAddress;
  final String lastDeviceFingerprint;
  const ExternalSessionTelemetry({
    required this.grantId,
    required this.tenantId,
    required this.documentId,
    required this.reviewerEmail,
    required this.viewCount,
    required this.lastActivityAt,
    required this.lastIpAddress,
    required this.lastDeviceFingerprint,
  });
  ExternalSessionTelemetry recordAccess({
    required String ipAddress,
    required String deviceFingerprint,
    DateTime? atTime,
  }) {
    return ExternalSessionTelemetry(
      grantId: grantId,
      tenantId: tenantId,
      documentId: documentId,
      reviewerEmail: reviewerEmail,
      viewCount: viewCount + 1,
      lastActivityAt: atTime ?? DateTime.now(),
      lastIpAddress: ipAddress,
      lastDeviceFingerprint: deviceFingerprint,
    );
  }
}
