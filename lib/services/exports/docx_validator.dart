import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

class ValidationResult {
  final bool valid;
  final List<String> errors;

  const ValidationResult({required this.valid, required this.errors});
}

class DocxValidator {
  static const List<String> requiredEntries = [
    '[Content_Types].xml',
    '_rels/.rels',
    'word/document.xml',
    'word/_rels/document.xml.rels',
  ];

  static String extractDocumentXml(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final docFile = archive.files.firstWhere(
      (f) => f.name == 'word/document.xml',
      orElse: () => throw StateError('Missing word/document.xml'),
    );
    final raw = docFile.content as List<int>;
    return utf8.decode(raw);
  }

  static ValidationResult validate(Uint8List bytes) {
    if (bytes.isEmpty) {
      return const ValidationResult(valid: false, errors: ['ZIP_PARSE_FAILED']);
    }

    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      return const ValidationResult(valid: false, errors: ['ZIP_PARSE_FAILED']);
    }

    if (archive.files.isEmpty) {
      return const ValidationResult(valid: false, errors: ['ZIP_PARSE_FAILED']);
    }

    final errors = <String>[];
    final fileMap = <String, ArchiveFile>{
      for (final f in archive.files) f.name: f,
    };

    for (final entry in requiredEntries) {
      if (!fileMap.containsKey(entry)) {
        errors.add('MISSING_FILE:$entry');
      }
    }

    if (fileMap.containsKey('word/document.xml')) {
      try {
        final docXml = utf8.decode(
          fileMap['word/document.xml']!.content as List<int>,
        );
        if (!docXml.contains('xmlns:w')) {
          errors.add('MISSING_WORD_NAMESPACE');
        }
        if (!docXml.contains('<w:document')) {
          errors.add('MISSING_W_DOCUMENT');
        }
        if (!docXml.contains('<w:body')) {
          errors.add('MISSING_W_BODY');
        }
      } catch (_) {
        errors.add('INVALID_DOCUMENT_XML');
      }
    }

    if (fileMap.containsKey('_rels/.rels')) {
      try {
        final relsXml = utf8.decode(
          fileMap['_rels/.rels']!.content as List<int>,
        );
        if (!relsXml.contains('Relationship')) {
          errors.add('MISSING_ROOT_RELATIONSHIP');
        }
      } catch (_) {
        errors.add('INVALID_RELS_XML');
      }
    }

    return ValidationResult(valid: errors.isEmpty, errors: errors);
  }
}
