import 'package:flutter/services.dart';

import '../core/localization/language_governance_engine.dart';

import '../services/messaging/messaging_attachment_service.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme/app_theme.dart';
import '../models/message_model.dart';
import '../services/exports/receipt_print_service.dart';
import '../services/offline/tmg_store.dart';

import 'tmg_messenger.dart';

class TmgChatBox extends StatefulWidget {
  final TmgStore store;
  final MessageChannel channel;
  final String branchId;
  final String currentRole;
  final String currentSenderName;
  final String title;

  const TmgChatBox({
    super.key,
    required this.store,
    required this.channel,
    required this.branchId,
    required this.currentRole,
    required this.currentSenderName,
    required this.title,
  });

  @override
  State<TmgChatBox> createState() => _TmgChatBoxState();
}

class _TmgChatBoxState extends State<TmgChatBox> {
  final TextEditingController _msgCtrl = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  Timer? _typingIdleTimer;
  String? _playingMessageId;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingMessageId = null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncReceiptsAndScroll();
    });
  }

  void _syncReceiptsAndScroll({bool animateScroll = false}) {
    widget.store.syncMessageDeliveryReceipts();
    widget.store.markThreadMessagesRead(
      channel: widget.channel,
      branchId: widget.branchId,
      readerRole: widget.currentRole,
      readerName: widget.currentSenderName,
    );
    if (_scrollCtrl.hasClients) {
      final target = _scrollCtrl.position.maxScrollExtent;
      if (animateScroll) {
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scrollCtrl.jumpTo(target);
      }
    }
  }

  void _onComposerChanged(String value) {
    final hasText = value.trim().isNotEmpty;
    widget.store.setTypingStatus(
      channel: widget.channel,
      branchId: widget.branchId,
      senderRole: widget.currentRole,
      senderName: widget.currentSenderName,
      isTyping: hasText,
    );
    _typingIdleTimer?.cancel();
    if (hasText) {
      _typingIdleTimer = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        widget.store.setTypingStatus(
          channel: widget.channel,
          branchId: widget.branchId,
          senderRole: widget.currentRole,
          senderName: widget.currentSenderName,
          isTyping: false,
        );
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _typingIdleTimer?.cancel();
    _msgCtrl.dispose();
    _inputFocusNode.dispose();
    _scrollCtrl.dispose();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  void _submitTextMessage() {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;

    widget.store.sendMessage(
      channel: widget.channel,
      branchId: widget.branchId,
      senderRole: widget.currentRole,
      senderName: widget.currentSenderName,
      text: text,
    );

    _typingIdleTimer?.cancel();
    _msgCtrl.clear();
    _inputFocusNode.requestFocus();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncReceiptsAndScroll(animateScroll: true);
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 75,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final photoCheck = MessagingAttachmentService.validateAttachment(
        type: ChatAttachmentType.image,
        fileName: picked.name,
        byteLength: bytes.length,
      );
      if (!photoCheck.isValid) {
        if (mounted) {
          TmgMessenger.error(context, photoCheck.error);
        }
        return;
      }
      final b64 = base64Encode(bytes);

      widget.store.sendMessage(
        channel: widget.channel,
        branchId: widget.branchId,
        senderRole: widget.currentRole,
        senderName: widget.currentSenderName,
        text: _msgCtrl.text.trim().isEmpty
            ? 'Sent a photo'
            : _msgCtrl.text.trim(),
        attachmentType: ChatAttachmentType.image,
        attachmentPath: picked.path,
        attachmentBase64: b64,
        attachmentName: picked.name,
      );
      _msgCtrl.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        TmgMessenger.info(context, 'Photo unavailable on this device: $e');
      }
    }
  }

  Future<void> _pickDocument() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'pdf',
          'xlsx',
          'xls',
          'csv',
          'doc',
          'docx',
          'png',
          'jpg',
          'jpeg',
        ],
      );
      if (files.isEmpty) return;

      final file = files.first;
      Uint8List? rawBytes = file.path != null
          ? await XFile(file.path!).readAsBytes()
          : null;
      if (rawBytes == null && !kIsWeb && file.path != null) {
        final f = File(file.path!);
        if (await f.exists()) {
          rawBytes = await f.readAsBytes();
        }
      }
      final b64 = rawBytes != null ? base64Encode(rawBytes) : null;
      final docCheck = MessagingAttachmentService.validateAttachment(
        type: ChatAttachmentType.file,
        fileName: file.name,
        byteLength: rawBytes?.length,
        base64Payload: b64,
      );
      if (!docCheck.isValid) {
        if (mounted) {
          TmgMessenger.error(context, docCheck.error);
        }
        return;
      }

      widget.store.sendMessage(
        channel: widget.channel,
        branchId: widget.branchId,
        senderRole: widget.currentRole,
        senderName: widget.currentSenderName,
        text: _msgCtrl.text.trim().isEmpty
            ? 'Shared document: ${file.name}'
            : _msgCtrl.text.trim(),
        attachmentType: ChatAttachmentType.file,
        attachmentPath: kIsWeb ? null : file.path,
        attachmentBase64: b64,
        attachmentName: file.name,
      );
      _msgCtrl.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        TmgMessenger.info(context, 'Could not pick file: $e');
      }
    }
  }

  Future<void> _toggleVoiceRecording() async {
    if (_isRecording) {
      await _stopAndSendRecording();
      return;
    }

    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          TmgMessenger.info(
            context,
            'Microphone permission required for voice notes.',
          );
        }
        return;
      }

      final outPath = kIsWeb
          ? ''
          : '${Directory.systemTemp.path}/tmg_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        RecordConfig(
          encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
          bitRate: 64000,
        ),
        path: outPath,
      );

      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _recordSeconds++);
        if (_recordSeconds >= 30) {
          await _stopAndSendRecording();
        }
      });
    } catch (e) {
      if (mounted) {
        TmgMessenger.info(context, 'Voice recording unavailable: $e');
      }
    }
  }

  Future<void> _stopAndSendRecording() async {
    _recordTimer?.cancel();
    final duration = _recordSeconds < 1 ? 1 : _recordSeconds;
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });

    try {
      final recordedPath = await _recorder.stop();
      if (recordedPath == null) return;

      String? b64;
      try {
        final bytes = await XFile(recordedPath).readAsBytes();
        if (bytes.isNotEmpty) {
          b64 = base64Encode(bytes);
        }
      } catch (_) {
        if (!kIsWeb) {
          final f = File(recordedPath);
          if (await f.exists()) {
            b64 = base64Encode(await f.readAsBytes());
          }
        }
      }

      widget.store.sendMessage(
        channel: widget.channel,
        branchId: widget.branchId,
        senderRole: widget.currentRole,
        senderName: widget.currentSenderName,
        text: 'Voice Note (0:${duration.toString().padLeft(2, '0')})',
        attachmentType: ChatAttachmentType.audio,
        attachmentPath: recordedPath,
        attachmentBase64: b64,
        attachmentName: 'Voice_Note_${duration}s.m4a',
        audioDurationSec: duration,
      );
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        TmgMessenger.info(context, 'Failed to save voice note: $e');
      }
    }
  }

  Future<void> _togglePlayAudio(ChatMessageModel m) async {
    if (_playingMessageId == m.id) {
      await _player.stop();
      setState(() => _playingMessageId = null);
      return;
    }

    try {
      await _player.stop();
      if (m.attachmentPath != null && kIsWeb && m.attachmentPath!.isNotEmpty) {
        await _player.play(UrlSource(m.attachmentPath!));
        setState(() => _playingMessageId = m.id);
      } else if (m.attachmentPath != null &&
          !kIsWeb &&
          File(m.attachmentPath!).existsSync()) {
        await _player.play(DeviceFileSource(m.attachmentPath!));
        setState(() => _playingMessageId = m.id);
      } else if (m.attachmentBase64 != null) {
        final bytes = base64Decode(m.attachmentBase64!);
        await _player.play(BytesSource(bytes));
        setState(() => _playingMessageId = m.id);
      } else {
        if (mounted) {
          TmgMessenger.info(context, 'Audio file unavailable on this device.');
        }
      }
    } catch (e) {
      if (mounted) {
        TmgMessenger.info(context, 'Audio playback error: $e');
      }
    }
  }

  void _showReceiptAttachSheet() {
    final receipts = widget.store.receiptsForBranch(widget.branchId);
    final fmt = NumberFormat('#,##0', 'en_US');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ATTACH POS RECEIPT TO CHAT',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 8),
            if (receipts.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No POS receipts generated yet for this branch.'),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: receipts.length,
                  itemBuilder: (_, i) {
                    final r = receipts[i];
                    return ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.receipt_long,
                        color: TmgColors.primaryNavy,
                      ),
                      title: Text(
                        '${r.receiptNumber} \u2022 ${fmt.format(r.finalTotalUGX)} ${r.currencyCode}',
                      ),
                      subtitle: Text(
                        '${r.customerName} \u2022 ${DateFormat('dd MMM HH:mm').format(r.createdAt)}',
                      ),
                      onTap: () {
                        final receiptText =
                            ReceiptPrintService.buildLocalizedWhatsAppReceiptText(
                              business: widget.store.activeBusiness,
                              receipt: r,
                              language: SupportedLanguage.fromCode(
                                widget.store.preferredLanguageCode,
                              ),
                            );
                        widget.store.sendMessage(
                          channel: widget.channel,
                          branchId: widget.branchId,
                          senderRole: widget.currentRole,
                          senderName: widget.currentSenderName,
                          text: receiptText,
                          attachmentType: ChatAttachmentType.receipt,
                          attachmentName: r.receiptNumber,
                        );
                        Navigator.pop(ctx);
                        setState(() {});
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openImagePreview(Uint8List bytes, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(title, style: const TextStyle(fontSize: 13)),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thread = widget.store.messages.where((m) {
      if (m.channel != widget.channel) return false;
      if (widget.branchId == 'ALL' || m.branchId == 'ALL') return true;
      return m.branchId == widget.branchId;
    }).toList();
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.forum, color: TmgColors.primaryNavy, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: widget.store.isCloudConnected
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.store.isCloudConnected
                              ? Icons.done_all
                              : Icons.check,
                          size: 13,
                          color: widget.store.isCloudConnected
                              ? const Color(0xFF15803D)
                              : const Color(0xFFB45309),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            widget.store.isCloudConnected
                                ? 'Online \u2022 Live Receipts'
                                : 'Offline \u2022 Queued (1 Tick)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: widget.store.isCloudConnected
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(),
            Container(
              constraints: const BoxConstraints(maxHeight: 280),
              child: SingleChildScrollView(
                controller: _scrollCtrl,
                child: Column(
                  children: [
                    if (thread.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No messages yet. Send text, photos, PDFs, receipts, or 30s voice notes below.',
                          style: TextStyle(
                            fontSize: 12,
                            color: TmgColors.textMuted,
                          ),
                        ),
                      ),
                    ...thread.map((m) {
                      final isSameRole = m.senderRole == widget.currentRole;
                      final isSameSender =
                          m.senderName.trim().toLowerCase() ==
                          widget.currentSenderName.trim().toLowerCase();
                      final isMe = isSameRole && isSameSender;
                      final canDelete =
                          isMe ||
                          widget.currentRole == 'BOSS' ||
                          widget.currentRole == 'ADMIN';
                      final effectiveState =
                          (m.deliveryState == MessageDeliveryState.read)
                          ? MessageDeliveryState.read
                          : (widget.store.isCloudConnected &&
                                (m.deliveryState ==
                                        MessageDeliveryState.delivered ||
                                    m.deliveryState ==
                                        MessageDeliveryState.sent))
                          ? MessageDeliveryState.delivered
                          : m.deliveryState;
                      final IconData receiptIcon = switch (effectiveState) {
                        MessageDeliveryState.read => Icons.done_all,
                        MessageDeliveryState.delivered => Icons.done_all,
                        MessageDeliveryState.sent => Icons.check,
                        MessageDeliveryState.failed => Icons.error_outline,
                        _ => Icons.access_time,
                      };
                      final Color receiptColor = switch (effectiveState) {
                        MessageDeliveryState.read => const Color(
                          0xFF38BDF8,
                        ), // WhatsApp Blue Ticks
                        MessageDeliveryState.delivered =>
                          TmgColors.onBrandMuted, // Double Grey/White Ticks
                        MessageDeliveryState.sent =>
                          TmgColors
                              .onBrandMuted, // Single Tick (Offline/Queued)
                        MessageDeliveryState.failed => TmgColors.negative,
                        _ => TmgColors.onBrand54,
                      };
                      final String receiptTooltip = switch (effectiveState) {
                        MessageDeliveryState.read => 'Read',
                        MessageDeliveryState.delivered => 'Delivered',
                        MessageDeliveryState.sent => 'Sent (Offline)',
                        MessageDeliveryState.failed => 'Failed',
                        _ => 'Pending',
                      };
                      return Align(
                        alignment: isMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(10),
                          constraints: const BoxConstraints(maxWidth: 320),
                          decoration: BoxDecoration(
                            color: isMe
                                ? TmgColors.primaryNavy
                                : TmgColors.border,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.max,
                                children: [
                                  Flexible(
                                    fit: FlexFit.tight,
                                    child: Text(
                                      '${m.senderName} \u2022 ${DateFormat('HH:mm').format(m.sentAt)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isMe
                                            ? TmgColors.executiveGold
                                            : TmgColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  if (isMe) ...[
                                    const SizedBox(width: 4),
                                    Tooltip(
                                      message: receiptTooltip,
                                      child: Icon(
                                        receiptIcon,
                                        key: Key(
                                          'msg_tick_${m.id}_${effectiveState.name}',
                                        ),
                                        size: 14,
                                        color: receiptColor,
                                      ),
                                    ),
                                  ],
                                  if (canDelete) ...[
                                    const SizedBox(width: 4),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () async {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text(
                                              'Delete Message?',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 16,
                                              ),
                                            ),
                                            content: const Text(
                                              'Remove this message or attachment from the chat thread?',
                                              style: TextStyle(fontSize: 13),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: const Text('Cancel'),
                                              ),
                                              ElevatedButton(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      TmgColors.statusRed,
                                                  foregroundColor:
                                                      TmgColors.onBrand,
                                                ),
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirm == true) {
                                          if (_playingMessageId == m.id) {
                                            await _player.stop();
                                            _playingMessageId = null;
                                          }
                                          widget.store.deleteMessage(m.id);
                                          if (mounted) setState(() {});
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.delete_outline,
                                          size: 14,
                                          color: isMe
                                              ? TmgColors.onBrandMuted
                                              : TmgColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              if (m.attachmentType ==
                                      ChatAttachmentType.image &&
                                  m.attachmentBase64 != null) ...[
                                Builder(
                                  builder: (_) {
                                    final bytes = base64Decode(
                                      m.attachmentBase64!,
                                    );
                                    return GestureDetector(
                                      onTap: () => _openImagePreview(
                                        bytes,
                                        m.attachmentName ?? 'Photo',
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.memory(
                                          bytes,
                                          height: 150,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 6),
                              ] else if (m.attachmentType ==
                                  ChatAttachmentType.file) ...[
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isMe
                                        ? TmgColors.onBrand54
                                        : TmgColors.onBrand,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.insert_drive_file,
                                        color: isMe
                                            ? TmgColors.executiveGold
                                            : TmgColors.primaryNavy,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          m.attachmentName ?? 'Document',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: isMe
                                                ? TmgColors.onBrand
                                                : TmgColors.textPrimary,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (m.attachmentPath != null &&
                                          !kIsWeb &&
                                          File(m.attachmentPath!).existsSync())
                                        IconButton(
                                          icon: Icon(
                                            Icons.share,
                                            size: 20,
                                            color: isMe
                                                ? TmgColors.executiveGold
                                                : TmgColors.primaryNavy,
                                          ),
                                          onPressed: () {
                                            final p = m.attachmentPath;
                                            if (p != null && p.isNotEmpty) {
                                              SharePlus.instance.share(
                                                ShareParams(files: [XFile(p)]),
                                              );
                                            }
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                              ] else if (m.attachmentType ==
                                  ChatAttachmentType.audio) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMe
                                        ? TmgColors.onBrand54
                                        : TmgColors.onBrand,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          _playingMessageId == m.id
                                              ? Icons.stop_circle
                                              : Icons.play_circle_fill,
                                          color: isMe
                                              ? TmgColors.executiveGold
                                              : TmgColors.statusGreen,
                                          size: 28,
                                        ),
                                        onPressed: () => _togglePlayAudio(m),
                                      ),
                                      Expanded(
                                        child: Text(
                                          'Voice Note \u2022 0:${(m.audioDurationSec ?? 1).toString().padLeft(2, '0')}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: isMe
                                                ? TmgColors.onBrand
                                                : TmgColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                              if (m.text.isNotEmpty)
                                Text(
                                  m.text,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isMe
                                        ? TmgColors.onBrand
                                        : TmgColors.textPrimary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  avatar: const Icon(
                    Icons.camera_alt,
                    size: 16,
                    color: TmgColors.primaryNavy,
                  ),
                  label: const Text('Camera', style: TextStyle(fontSize: 11)),
                  onPressed: () => _pickPhoto(ImageSource.camera),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.photo_library,
                    size: 16,
                    color: TmgColors.primaryNavy,
                  ),
                  label: const Text('Gallery', style: TextStyle(fontSize: 11)),
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.attach_file,
                    size: 16,
                    color: TmgColors.primaryNavy,
                  ),
                  label: const Text(
                    'File / PDF',
                    style: TextStyle(fontSize: 11),
                  ),
                  onPressed: _pickDocument,
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.receipt_long,
                    size: 16,
                    color: TmgColors.primaryNavy,
                  ),
                  label: const Text('Receipt', style: TextStyle(fontSize: 11)),
                  onPressed: _showReceiptAttachSheet,
                ),
                ActionChip(
                  backgroundColor: _isRecording ? TmgColors.statusRed : null,
                  avatar: Icon(
                    _isRecording ? Icons.stop : Icons.mic,
                    size: 16,
                    color: _isRecording
                        ? TmgColors.onBrand
                        : TmgColors.statusRed,
                  ),
                  label: Text(
                    _isRecording
                        ? 'Stop & Send (0:${_recordSeconds.toString().padLeft(2, '0')}/0:30)'
                        : 'Voice Note',
                    style: TextStyle(
                      fontSize: 11,
                      color: _isRecording
                          ? TmgColors.onBrand
                          : TmgColors.textPrimary,
                      fontWeight: _isRecording
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                  onPressed: _toggleVoiceRecording,
                ),
              ],
            ),
            Builder(
              builder: (_) {
                final typers = widget.store.activeTypersForThread(
                  channel: widget.channel,
                  branchId: widget.branchId,
                  excludeRole: widget.currentRole,
                  excludeName: widget.currentSenderName,
                );
                if (typers.isEmpty) return const SizedBox(height: 8);
                return Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 6),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: TmgColors.statusGreen,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${typers.join(', ')} is typing...',
                          style: const TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                            color: TmgColors.statusGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            SafeArea(
              top: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Focus(
                      onKeyEvent: (_, event) {
                        if (event is KeyDownEvent &&
                            event.logicalKey == LogicalKeyboardKey.enter &&
                            !HardwareKeyboard.instance.isShiftPressed) {
                          _submitTextMessage();
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: TextField(
                        key: const Key('chat_composer_input'),
                        controller: _msgCtrl,
                        focusNode: _inputFocusNode,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.send,
                        onChanged: _onComposerChanged,
                        onSubmitted: (_) => _submitTextMessage(),
                        decoration: const InputDecoration(
                          hintText: 'Type a message (Enter to send, Shift+Enter for new line)...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('chat_composer_send_btn'),
                    style: IconButton.styleFrom(
                      backgroundColor: TmgColors.statusGreen,
                    ),
                    onPressed: _submitTextMessage,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
