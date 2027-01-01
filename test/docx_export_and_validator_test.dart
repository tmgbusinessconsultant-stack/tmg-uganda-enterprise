import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tmg_app/services/exports/ai_document_docx_service.dart';
import 'package:tmg_app/services/exports/docx_validator.dart';

void main() {
  group('Production DOCX Exporter & DocxValidator Suite', () {
    test('1. Renders Headings, Sub-headings, Bullets, Numbered Lists, Nested Bullets & Branded Tables', () {
      const sample = '''
# EXECUTIVE SUMMARY

## MARKET ANALYSIS

Revenue increasing across Doha & Kampala.

\u2022 Revenue Growth
  \u2022 Child Bullet
    \u2022 Grandchild Bullet

1. Market Expansion
2. New Locations

| Year | Revenue | Profit |
|------|---------|--------|
| 2027 | 100000  | 25000  |
| 2028 | 150000  | 42000  |
| 2029 | 220000  | 65000  |
''';
      final bytes = AiDocumentDocxService.buildDocxBytes(
        title: 'Business Plan',
        content: sample,
      );

      final result = DocxValidator.validate(bytes);
      expect(result.valid, isTrue, reason: result.errors.join(', '));

      final xml = DocxValidator.extractDocumentXml(bytes);
      expect(xml, contains('EXECUTIVE SUMMARY'));
      expect(xml, contains('w:sz w:val="34"'));
      expect(xml, contains('MARKET ANALYSIS'));
      expect(xml, contains('w:sz w:val="28"'));
      expect(xml, contains('Revenue Growth'));
      expect(xml, contains('w:left="960"'));
      expect(xml, contains('w:left="1200"'));
      expect(xml, contains('1. Market Expansion'));
      expect(xml, contains('<w:tbl'));
      expect(xml, contains('tblBorders'));
      expect(xml, contains('D4AF37'));
      expect(xml, contains('F2F2F2'));
    });

    test('2. Strips HTML Tags & Entities Before Building DOCX XML', () {
      const dirtyHtml =
          '<ul class="___14cu5j8"><li>Clause 1 &amp; Terms&nbsp;Here</li></ul>';
      final bytes = AiDocumentDocxService.buildDocxBytes(
        title: 'Contract & NDA',
        content: dirtyHtml,
      );

      final result = DocxValidator.validate(bytes);
      expect(result.valid, isTrue);

      final xml = DocxValidator.extractDocumentXml(bytes);
      expect(xml, contains('Clause 1 &amp; Terms Here'));
      expect(xml, isNot(contains('___14cu5j8')));
      expect(xml, isNot(contains('&nbsp;')));
    });

    test(
      '3. Validator Rejects Corrupt / Truncated Bytes With ZIP_PARSE_FAILED',
      () {
        final corrupt = Uint8List(4);
        final res = DocxValidator.validate(corrupt);
        expect(res.valid, isFalse);
        expect(res.errors, contains('ZIP_PARSE_FAILED'));
      },
    );
  });
}
