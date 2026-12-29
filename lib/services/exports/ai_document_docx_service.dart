import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:share_plus/share_plus.dart';

import '../history/ai_document_history_service.dart';
import 'docx_validator.dart';

class AiDocumentDocxService {
  static String _clean(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  static String _escape(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static bool _isTableRow(String trimmed) {
    return trimmed.startsWith('|') &&
        trimmed.endsWith('|') &&
        trimmed.length >= 3;
  }

  static bool _isTableSeparator(String trimmed) {
    if (!_isTableRow(trimmed)) return false;
    final inner = trimmed.substring(1, trimmed.length - 1).trim();
    return RegExp(r'^[\s|:\-]+$').hasMatch(inner);
  }

  static List<String> _splitTableCells(String trimmed) {
    final inner = trimmed.substring(1, trimmed.length - 1);
    return inner.split('|').map((c) => c.trim()).toList();
  }

  static String _buildTableXml(List<String> tableLines) {
    final rows = <List<String>>[];
    for (final line in tableLines) {
      if (_isTableSeparator(line)) continue;
      rows.add(_splitTableCells(line));
    }
    if (rows.isEmpty) return '';

    final buf = StringBuffer();
    buf.writeln('''
      <w:tbl>
        <w:tblPr>
          <w:tblBorders>
            <w:top w:val="single" w:sz="8" w:color="000000"/>
            <w:left w:val="single" w:sz="8" w:color="000000"/>
            <w:bottom w:val="single" w:sz="8" w:color="000000"/>
            <w:right w:val="single" w:sz="8" w:color="000000"/>
            <w:insideH w:val="single" w:sz="8" w:color="808080"/>
            <w:insideV w:val="single" w:sz="8" w:color="808080"/>
          </w:tblBorders>
        </w:tblPr>
    ''');

    for (int r = 0; r < rows.length; r++) {
      final isHeader = r == 0;
      final fill = isHeader ? 'D4AF37' : ((r % 2 == 1) ? 'FFFFFF' : 'F2F2F2');
      buf.writeln('<w:tr>');
      for (final cell in rows[r]) {
        final boldTag = isHeader ? '<w:b/>' : '';
        buf.writeln('''
          <w:tc>
            <w:tcPr><w:shd w:val="clear" w:color="auto" w:fill="$fill"/></w:tcPr>
            <w:p>
              <w:r>
                <w:rPr>$boldTag<w:sz w:val="20"/></w:rPr>
                <w:t xml:space="preserve">${_escape(cell)}</w:t>
              </w:r>
            </w:p>
          </w:tc>
        ''');
      }
      buf.writeln('</w:tr>');
    }

    buf.writeln('</w:tbl><w:p/>');
    return buf.toString();
  }

  static Uint8List buildDocxBytes({
    required String title,
    required String content,
  }) {
    final cleanTitle = _clean(title);
    final cleanContent = _clean(content);
    final rawLines = cleanContent.split('\n');

    final body = StringBuffer();
    body.writeln('''
      <w:p>
        <w:pPr><w:pBdr><w:bottom w:val="single" w:sz="12" w:space="4" w:color="D4AF37"/></w:pBdr></w:pPr>
        <w:r>
          <w:rPr><w:b/><w:color w:val="0A192F"/><w:sz w:val="22"/></w:rPr>
          <w:t>TMG BUSINESS CONSULTING</w:t>
        </w:r>
      </w:p>
      <w:p>
        <w:pPr><w:spacing w:before="120" w:after="160"/></w:pPr>
        <w:r>
          <w:rPr><w:b/><w:color w:val="0A192F"/><w:sz w:val="32"/></w:rPr>
          <w:t>${_escape(cleanTitle.toUpperCase())}</w:t>
        </w:r>
      </w:p>
    ''');

    int i = 0;
    while (i < rawLines.length) {
      final rawLine = rawLines[i];
      final leadingSpaces = rawLine.length - rawLine.trimLeft().length;
      final trimmed = rawLine.trim();

      if (trimmed.isEmpty) {
        body.writeln('<w:p/>');
        i++;
        continue;
      }

      if (_isTableRow(trimmed)) {
        final tableBlock = <String>[];
        while (i < rawLines.length && _isTableRow(rawLines[i].trim())) {
          tableBlock.add(rawLines[i].trim());
          i++;
        }
        body.writeln(_buildTableXml(tableBlock));
        continue;
      }

      if (trimmed.startsWith('## ')) {
        final sub = trimmed.substring(3).trim();
        body.writeln('''
          <w:p>
            <w:pPr><w:spacing w:before="180" w:after="80"/></w:pPr>
            <w:r>
              <w:rPr><w:b/><w:color w:val="0A192F"/><w:sz w:val="28"/></w:rPr>
              <w:t>${_escape(sub)}</w:t>
            </w:r>
          </w:p>
        ''');
        i++;
        continue;
      }

      if (trimmed.startsWith('# ')) {
        final h = trimmed.substring(2).trim();
        body.writeln('''
          <w:p>
            <w:pPr><w:spacing w:before="220" w:after="100"/></w:pPr>
            <w:r>
              <w:rPr><w:b/><w:color w:val="0A192F"/><w:sz w:val="34"/></w:rPr>
              <w:t>${_escape(h)}</w:t>
            </w:r>
          </w:p>
        ''');
        i++;
        continue;
      }

      if (trimmed.startsWith('\u2022 ') || trimmed.startsWith('- ')) {
        final itemText = trimmed.substring(2).trim();
        final indent = 720 + (leadingSpaces * 120);
        body.writeln('''
          <w:p>
            <w:pPr><w:ind w:left="$indent"/></w:pPr>
            <w:r>
              <w:rPr><w:sz w:val="22"/></w:rPr>
              <w:t xml:space="preserve">\u2022 ${_escape(itemText)}</w:t>
            </w:r>
          </w:p>
        ''');
        i++;
        continue;
      }

      if (RegExp(r'^\d+\.\s+').hasMatch(trimmed)) {
        final indent = 720 + (leadingSpaces * 120);
        body.writeln('''
          <w:p>
            <w:pPr><w:ind w:left="$indent"/></w:pPr>
            <w:r>
              <w:rPr><w:sz w:val="22"/></w:rPr>
              <w:t xml:space="preserve">${_escape(trimmed)}</w:t>
            </w:r>
          </w:p>
        ''');
        i++;
        continue;
      }

      body.writeln('''
        <w:p>
          <w:r>
            <w:rPr><w:sz w:val="22"/></w:rPr>
            <w:t xml:space="preserve">${_escape(trimmed)}</w:t>
          </w:r>
        </w:p>
      ''');
      i++;
    }

    const xmlDecl =
        '<'
        '?xml version="1.0" encoding="UTF-8" standalone="yes"?'
        '>';
    const ctNs =
        'http://'
        'schemas.openxmlformats.org/package/2006/content-types';
    const relsNs =
        'http://'
        'schemas.openxmlformats.org/package/2006/relationships';
    const docRelType =
        'http://'
        'schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument';
    const wMainNs =
        'http://'
        'schemas.openxmlformats.org/wordprocessingml/2006/main';

    const contentTypesXml =
        '$xmlDecl\n'
        '<Types xmlns="$ctNs">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '</Types>';

    const relsXml =
        '$xmlDecl\n'
        '<Relationships xmlns="$relsNs">'
        '<Relationship Id="rId1" Type="$docRelType" Target="word/document.xml"/>'
        '</Relationships>';

    const documentRelsXml =
        '$xmlDecl\n'
        '<Relationships xmlns="$relsNs"/>';

    final documentXml =
        '''$xmlDecl
<w:document xmlns:w="$wMainNs">
  <w:body>
    $body
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>
    </w:sectPr>
  </w:body>
</w:document>''';

    final archive = Archive();
    void addEntry(String path, String xml) {
      final encoded = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, encoded.length, encoded));
    }

    addEntry('[Content_Types].xml', contentTypesXml);
    addEntry('_rels/.rels', relsXml);
    addEntry('word/document.xml', documentXml);
    addEntry('word/_rels/document.xml.rels', documentRelsXml);

    final zipped = ZipEncoder().encode(archive);
    return Uint8List.fromList(zipped ?? const <int>[]);
  }

  static Future<XFile> exportDocx({
    required String title,
    required String content,
    String slug = 'document',
  }) async {
    final bytes = buildDocxBytes(title: title, content: content);
    final validation = DocxValidator.validate(bytes);
    if (!validation.valid) {
      throw Exception(
        'DOCX validation failed: ${validation.errors.join(', ')}',
      );
    }

    final safeSlug = slug.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName =
        'TMG_${safeSlug}_${DateTime.now().millisecondsSinceEpoch}.docx';
    final xFile = XFile.fromData(
      bytes,
      mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      name: fileName,
    );

    AiDocumentHistoryService.logEvent('$title Exported DOCX');
    await SharePlus.instance.share(
      ShareParams(files: [xFile], text: title, subject: title),
    );
    return xFile;
  }
}
