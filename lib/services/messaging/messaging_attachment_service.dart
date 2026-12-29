import '../../models/message_model.dart';

class AttachmentValidationResult {
  final bool isValid;
  final String error;

  const AttachmentValidationResult({required this.isValid, this.error = ''});
}

/// Validates chat photos, documents, voice notes, and receipt attachments
/// while accounting for Base64 (+33%) expansion under Firestore's 1 MiB limit.
class MessagingAttachmentService {
  static const int maxRawInlineBytes = 600 * 1024;
  static const int maxEncodedBase64Chars = 820 * 1024;
  static const int maxVoiceSeconds = 120;

  static const Set<String> allowedImageExtensions = {
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
  };

  static const Set<String> allowedDocumentExtensions = {
    'pdf',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'csv',
    'txt',
  };

  static const Set<String> allowedAudioExtensions = {
    'm4a',
    'aac',
    'mp3',
    'wav',
    'ogg',
    'opus',
  };

  static String _extensionOf(String? fileName) {
    final clean = (fileName ?? '').trim().toLowerCase();
    final dot = clean.lastIndexOf('.');
    if (dot < 0 || dot == clean.length - 1) return '';
    return clean.substring(dot + 1);
  }

  static AttachmentValidationResult validateAttachment({
    required ChatAttachmentType type,
    String? fileName,
    int? byteLength,
    String? base64Payload,
    int? audioDurationSec,
  }) {
    if (type == ChatAttachmentType.none) {
      return const AttachmentValidationResult(isValid: true);
    }

    if (byteLength != null && byteLength <= 0) {
      return const AttachmentValidationResult(
        isValid: false,
        error: 'Attachment file is empty.',
      );
    }

    if (byteLength != null && byteLength > maxRawInlineBytes) {
      final kb = (maxRawInlineBytes / 1024).round();
      return AttachmentValidationResult(
        isValid: false,
        error:
            'Attachment exceeds maximum allowed size (${kb}KB raw / 820KB encoded).',
      );
    }

    if (base64Payload != null && base64Payload.length > maxEncodedBase64Chars) {
      return const AttachmentValidationResult(
        isValid: false,
        error:
            'Encoded attachment exceeds Firestore-safe payload limit (820KB).',
      );
    }

    if (type == ChatAttachmentType.receipt) {
      return const AttachmentValidationResult(isValid: true);
    }

    final ext = _extensionOf(fileName);
    if (type == ChatAttachmentType.image) {
      if (ext.isNotEmpty && !allowedImageExtensions.contains(ext)) {
        return AttachmentValidationResult(
          isValid: false,
          error: 'Unsupported image format (.$ext). Allowed: PNG, JPG, WEBP.',
        );
      }
      return const AttachmentValidationResult(isValid: true);
    }

    if (type == ChatAttachmentType.file) {
      if (ext.isEmpty || !allowedDocumentExtensions.contains(ext)) {
        return const AttachmentValidationResult(
          isValid: false,
          error: 'Unsupported or unsafe document type. Allowed: PDF, DOCX, XLSX, CSV, TXT.',
        );
      }
      return const AttachmentValidationResult(isValid: true);
    }

    if (type == ChatAttachmentType.audio) {
      if (audioDurationSec != null && audioDurationSec > maxVoiceSeconds) {
        return const AttachmentValidationResult(
          isValid: false,
          error: 'Voice note exceeds maximum duration (120 seconds).',
        );
      }
      if (ext.isNotEmpty && !allowedAudioExtensions.contains(ext)) {
        return AttachmentValidationResult(
          isValid: false,
          error: 'Unsupported audio format (.$ext).',
        );
      }
      return const AttachmentValidationResult(isValid: true);
    }

    return const AttachmentValidationResult(
      isValid: false,
      error: 'Invalid attachment type.',
    );
  }
}
