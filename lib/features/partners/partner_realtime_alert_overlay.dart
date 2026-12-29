import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../models/partners/partner_job.dart';
import '../../models/partners/partner_notification.dart';
import '../../services/offline/tmg_store.dart';

/// Global wrapper that listens to [TmgStore.allPartnerNotifications] and displays
/// an immediate top banner + haptic/sound alert whenever a new notification arrives
/// anywhere in the app (including live Firestore snapshots from other devices).
class PartnerRealtimeAlertOverlay extends StatefulWidget {
  final TmgStore store;
  final Widget child;

  const PartnerRealtimeAlertOverlay({
    super.key,
    required this.store,
    required this.child,
  });

  @override
  State<PartnerRealtimeAlertOverlay> createState() =>
      _PartnerRealtimeAlertOverlayState();
}

class _PartnerRealtimeAlertOverlayState
    extends State<PartnerRealtimeAlertOverlay> {
  final Set<String> _seenIds = <String>{};
  PartnerNotification? _activeBanner;

  @override
  void initState() {
    super.initState();
    for (final n in widget.store.allPartnerNotifications) {
      _seenIds.add(n.notificationId);
    }
    widget.store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStoreChanged);
    super.dispose();
  }

  bool _isRelevantToCurrentActor(PartnerNotification n) {
    final partner = widget.store.activePartnerSession;
    if (partner != null) {
      return n.recipientRole == 'PARTNER' &&
          (n.recipientId == partner.partnerId ||
              n.recipientId == 'ALL_VERIFIED');
    }
    final bizId = widget.store.activeBusinessId;
    if (bizId.isNotEmpty) {
      return (n.recipientRole == 'BUSINESS' && n.recipientId == bizId) ||
          n.recipientRole == 'ADMIN';
    }
    return false;
  }

  void _onStoreChanged() {
    if (!mounted) return;
    PartnerNotification? newest;
    for (final n in widget.store.allPartnerNotifications) {
      if (!_seenIds.contains(n.notificationId)) {
        _seenIds.add(n.notificationId);
        if (!n.isRead && _isRelevantToCurrentActor(n) && newest == null) {
          newest = n;
        }
      }
    }
    if (newest != null) {
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.alert);
      setState(() => _activeBanner = newest);
      final shownId = newest.notificationId;
      Future<void>.delayed(const Duration(seconds: 5), () {
        if (mounted && _activeBanner?.notificationId == shownId) {
          setState(() => _activeBanner = null);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final banner = _activeBanner;
    return Stack(
      children: [
        widget.child,
        if (banner != null)
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            right: 12,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(12),
              color: TmgColors.primaryNavy,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  widget.store.markPartnerNotificationRead(
                    banner.notificationId,
                  );
                  setState(() => _activeBanner = null);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.notifications_active_rounded,
                        color: Color(0xFF6EE7B7),
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              banner.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: TmgColors.onBrand,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              banner.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: TmgColors.onBrandMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          widget.store.markPartnerNotificationRead(
                            banner.notificationId,
                          );
                          setState(() => _activeBanner = null);
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.close,
                            color: TmgColors.onBrandMuted,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Reusable Per-Job Real-Time Chat Modal Sheet for Partners, Businesses & Admins.
Future<void> showPartnerJobChatSheet({
  required BuildContext context,
  required TmgStore store,
  required PartnerJob job,
  required String senderRole,
  required String senderName,
}) {
  final msgCtrl = TextEditingController();
  final attachCtrl = TextEditingController();
  bool showAttachmentField = false;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: 430,
          child: ListenableBuilder(
            listenable: store,
            builder: (_, _) {
              final messages = store.messagesForPartnerJob(job.jobId);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.chat_bubble_rounded,
                        color: TmgColors.primaryNavy,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Job Chat \u2022 ${job.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const Divider(height: 12),
                  Expanded(
                    child: messages.isEmpty
                        ? const Center(
                            child: Text(
                              'No messages yet. Coordinate pickup, gate access, or proof below.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: TmgColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: messages.length,
                            itemBuilder: (_, idx) {
                              final m = messages[idx];
                              final isMine = m.senderRole == senderRole;
                              return Align(
                                alignment: isMine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  constraints: const BoxConstraints(
                                    maxWidth: 290,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMine
                                        ? TmgColors.primaryNavy
                                        : const Color(0xFFEEF2F7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${m.senderName} (${m.senderRole})',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isMine
                                              ? TmgColors.onBrandMuted
                                              : TmgColors.textSecondary,
                                        ),
                                      ),
                                      if (m.body.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          m.body,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: isMine
                                                ? TmgColors.onBrand
                                                : TmgColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                      if (m.attachmentUrl != null &&
                                          m.attachmentUrl!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Attachment: ${m.attachmentUrl}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            decoration:
                                                TextDecoration.underline,
                                            color: isMine
                                                ? const Color(0xFF6EE7B7)
                                                : TmgColors.primaryNavy,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  if (showAttachmentField) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: attachCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Photo / Document URL (optional)',
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Attach photo/receipt URL',
                        icon: Icon(
                          Icons.attach_file_rounded,
                          color: showAttachmentField
                              ? TmgColors.statusGreen
                              : TmgColors.primaryNavy,
                        ),
                        onPressed: () => setSheetState(
                          () => showAttachmentField = !showAttachmentField,
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: msgCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Write message...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TmgColors.primaryNavy,
                          foregroundColor: TmgColors.onBrand,
                        ),
                        onPressed: () {
                          final err = store.sendPartnerJobMessage(
                            jobId: job.jobId,
                            senderRole: senderRole,
                            senderName: senderName,
                            body: msgCtrl.text,
                            attachmentUrl: attachCtrl.text,
                          );
                          if (err == null) {
                            msgCtrl.clear();
                            attachCtrl.clear();
                          }
                        },
                        child: const Text('Send'),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
