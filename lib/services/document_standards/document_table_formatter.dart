// F4 family: docs/families/F4.md
class DocumentTableFormatter {
  static String formatTable({
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    if (headers.isEmpty) return '';
    final cleanHeaders = headers.map((h) => h.trim()).toList();
    final headerLine = '| ${cleanHeaders.join(' | ')} |';
    final separatorLine =
        '| ${List<String>.filled(cleanHeaders.length, '---').join(' | ')} |';

    final buffer = StringBuffer()
      ..writeln(headerLine)
      ..writeln(separatorLine);

    for (final row in rows) {
      final cells = List<String>.generate(cleanHeaders.length, (idx) {
        if (idx >= row.length) return '-';
        return row[idx].replaceAll('\n', ' ').replaceAll('|', '/').trim();
      });
      buffer.writeln('| ${cells.join(' | ')} |');
    }
    return buffer.toString().trimRight();
  }
}
