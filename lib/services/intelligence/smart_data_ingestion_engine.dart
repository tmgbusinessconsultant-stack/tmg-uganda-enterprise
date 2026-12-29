import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;

import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/business_ontology.dart';
import '../../core/ontology/money.dart';
import 'schema_inference_engine.dart';
import 'unified_dataset.dart';

class SmartDataIngestionEngine {
  static UnifiedDataset ingestBytes({
    required TenantDataContext tenant,
    required Uint8List bytes,
    required String fileName,
    Map<String, CanonicalField> manualMappings = const {},
  }) {
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.autoEtl);
    final lower = fileName.trim().toLowerCase();
    if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
      return _ingestExcel(
        tenant: tenant,
        bytes: bytes,
        fileName: fileName,
        manualMappings: manualMappings,
      );
    }
    final text = utf8.decode(bytes, allowMalformed: true);
    if (lower.endsWith('.json') ||
        text.trimLeft().startsWith('[') ||
        text.trimLeft().startsWith('{')) {
      return _ingestJson(
        tenant: tenant,
        rawJson: text,
        fileName: fileName,
        manualMappings: manualMappings,
      );
    }
    return ingestCsvText(
      tenant: tenant,
      csvText: text,
      sourceName: fileName,
      manualMappings: manualMappings,
    );
  }

  static UnifiedDataset ingestCsvText({
    required TenantDataContext tenant,
    required String csvText,
    required String sourceName,
    Map<String, CanonicalField> manualMappings = const {},
  }) {
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.autoEtl);
    final lines = csvText
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      return UnifiedDataset.empty(
        tenant: tenant,
        sourceName: sourceName,
        format: IngestedSourceFormat.csv,
      );
    }

    final delimiter = _detectDelimiter(lines.first);
    final parsed = lines
        .map<List<dynamic>>((l) => _splitDelimitedLine(l, delimiter))
        .toList();
    final headerRowIdx = _findHeaderRowIndex(parsed);
    final headers = parsed[headerRowIdx]
        .map((c) => c.toString().trim())
        .toList();
    final dataRows = parsed.skip(headerRowIdx + 1).toList();

    return _buildUnifiedDataset(
      tenant: tenant,
      sourceName: sourceName,
      format: IngestedSourceFormat.csv,
      sheetName: 'CSV',
      headers: headers,
      rawRows: dataRows,
      manualMappings: manualMappings,
    );
  }

  static UnifiedDataset _ingestExcel({
    required TenantDataContext tenant,
    required Uint8List bytes,
    required String fileName,
    Map<String, CanonicalField> manualMappings = const {},
  }) {
    final workbook = xl.Excel.decodeBytes(bytes);
    if (workbook.tables.isEmpty) {
      return UnifiedDataset.empty(
        tenant: tenant,
        sourceName: fileName,
        format: IngestedSourceFormat.xlsx,
      );
    }

    String bestSheet = workbook.tables.keys.first;
    int bestRows = 0;
    for (final entry in workbook.tables.entries) {
      if (entry.value.maxRows > bestRows) {
        bestRows = entry.value.maxRows;
        bestSheet = entry.key;
      }
    }

    final table = workbook.tables[bestSheet]!;
    final matrix = <List<dynamic>>[];
    for (final row in table.rows) {
      matrix.add(
        row
            .map<dynamic>((cell) => _extractExcelCellValue(cell?.value))
            .toList(),
      );
    }
    if (matrix.isEmpty) {
      return UnifiedDataset.empty(
        tenant: tenant,
        sourceName: fileName,
        format: IngestedSourceFormat.xlsx,
      );
    }

    final headerIdx = _findHeaderRowIndex(matrix);
    final headers = matrix[headerIdx]
        .map((c) => (c ?? '').toString().trim())
        .toList();
    final dataRows = matrix.skip(headerIdx + 1).toList();

    return _buildUnifiedDataset(
      tenant: tenant,
      sourceName: fileName,
      format: IngestedSourceFormat.xlsx,
      sheetName: bestSheet,
      headers: headers,
      rawRows: dataRows,
      manualMappings: manualMappings,
    );
  }

  static UnifiedDataset _ingestJson({
    required TenantDataContext tenant,
    required String rawJson,
    required String fileName,
    Map<String, CanonicalField> manualMappings = const {},
  }) {
    final decoded = jsonDecode(rawJson);
    List<dynamic> items = const <dynamic>[];
    if (decoded is List) {
      items = decoded;
    } else if (decoded is Map) {
      for (final key in ['records', 'data', 'items', 'rows', 'sales']) {
        if (decoded[key] is List) {
          items = decoded[key] as List<dynamic>;
          break;
        }
      }
    }
    final maps = items
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    if (maps.isEmpty) {
      return UnifiedDataset.empty(
        tenant: tenant,
        sourceName: fileName,
        format: IngestedSourceFormat.json,
      );
    }

    final headerSet = <String>{};
    for (final m in maps) {
      headerSet.addAll(m.keys.map((k) => k.trim()));
    }
    final headers = headerSet.toList();
    final rows = maps
        .map<List<dynamic>>((m) => headers.map<dynamic>((h) => m[h]).toList())
        .toList();

    return _buildUnifiedDataset(
      tenant: tenant,
      sourceName: fileName,
      format: IngestedSourceFormat.json,
      sheetName: 'JSON',
      headers: headers,
      rawRows: rows,
      manualMappings: manualMappings,
    );
  }

  static UnifiedDataset _buildUnifiedDataset({
    required TenantDataContext tenant,
    required String sourceName,
    required IngestedSourceFormat format,
    required String sheetName,
    required List<String> headers,
    required List<List<dynamic>> rawRows,
    required Map<String, CanonicalField> manualMappings,
  }) {
    final schema = SchemaInferenceEngine.inferSchema(
      tenant: tenant,
      headers: headers,
      sampleRows: rawRows,
      manualOverrides: manualMappings,
    );

    final issues = <DataQualityIssue>[];
    final records = <UnifiedRecord>[];
    final seenFingerprints = <String>{};
    int emptyDropped = 0;
    int dupesDropped = 0;
    int normalizedCount = 0;
    int populatedCells = 0;
    int totalExpectedCells = 0;

    for (int rIdx = 0; rIdx < rawRows.length; rIdx++) {
      final row = rawRows[rIdx];
      final nonEmpty = row
          .where((c) => c != null && c.toString().trim().isNotEmpty)
          .length;
      if (nonEmpty == 0) {
        emptyDropped++;
        continue;
      }

      final fingerprint = row
          .map((c) => (c ?? '').toString().trim().toLowerCase())
          .join('|');
      if (seenFingerprints.contains(fingerprint)) {
        dupesDropped++;
        issues.add(
          DataQualityIssue(
            rowIndex: rIdx + 2,
            columnName: '*',
            severity: 'CLEANED',
            message: 'Removed duplicate row',
          ),
        );
        continue;
      }
      seenFingerprints.add(fingerprint);

      final canonical = <CanonicalField, dynamic>{};
      final unmapped = <String, dynamic>{};

      for (int cIdx = 0; cIdx < headers.length; cIdx++) {
        final h = headers[cIdx];
        if (h.isEmpty) continue;
        totalExpectedCells++;
        final rawVal = cIdx < row.length ? row[cIdx] : null;
        if (rawVal == null || rawVal.toString().trim().isEmpty) continue;
        populatedCells++;

        final mappedField = schema.confirmedMappings[h];
        if (mappedField == null) {
          unmapped[h] = rawVal.toString().trim();
          continue;
        }

        final coerced = _coerceValue(
          field: mappedField,
          rawVal: rawVal,
          defaultCurrency: tenant.currencyCode,
        );
        if (coerced.wasNormalized) normalizedCount++;
        canonical[mappedField] = coerced.value;
      }

      records.add(
        UnifiedRecord(
          sourceRowNumber: rIdx + 2,
          sheetName: sheetName,
          canonicalValues: canonical,
          unmappedAttributes: unmapped,
        ),
      );
    }

    final completeness = totalExpectedCells == 0
        ? 100.0
        : double.parse(
            ((populatedCells / totalExpectedCells) * 100.0).toStringAsFixed(1),
          );

    return UnifiedDataset(
      datasetId: 'DS-${DateTime.now().millisecondsSinceEpoch}',
      businessId: tenant.businessId,
      workspaceId: tenant.workspaceId,
      sourceName: sourceName,
      sourceFormat: format,
      currencyCode: tenant.currencyCode,
      ingestedAtUtc: DateTime.now().toUtc(),
      rawHeaders: headers,
      columnMappings: schema.confirmedMappings,
      records: records,
      qualityReport: DataQualityReport(
        rawRowCount: rawRows.length,
        cleanRowCount: records.length,
        emptyRowsDropped: emptyDropped,
        duplicateRowsDropped: dupesDropped,
        valuesNormalizedCount: normalizedCount,
        completenessPercent: completeness,
        issues: issues,
      ),
    );
  }

  static _CoercedValue _coerceValue({
    required CanonicalField field,
    required dynamic rawVal,
    required String defaultCurrency,
  }) {
    if (field == CanonicalField.transactionDate) {
      if (rawVal is DateTime) return _CoercedValue(rawVal, false);
      final str = rawVal.toString().trim();
      final iso = DateTime.tryParse(str);
      if (iso != null) return _CoercedValue(iso, false);
      final slash = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})$')
          .firstMatch(str);
      if (slash != null) {
        final a = int.parse(slash.group(1)!);
        final b = int.parse(slash.group(2)!);
        var y = int.parse(slash.group(3)!);
        if (y < 100) y += 2000;
        final month = a > 12 ? b : a;
        final day = a > 12 ? a : b;
        return _CoercedValue(
          DateTime(y, month.clamp(1, 12), day.clamp(1, 31)),
          true,
        );
      }
      return _CoercedValue(str, false);
    }
    final isMoney = {
      CanonicalField.revenue,
      CanonicalField.expense,
      CanonicalField.cogs,
      CanonicalField.tax,
      CanonicalField.discount,
    }.contains(field);
    if (isMoney) {
      if (rawVal is num) {
        return _CoercedValue(
          Money(amount: rawVal.toDouble(), currencyCode: defaultCurrency),
          false,
        );
      }
      final str = rawVal.toString().trim();
      final currMatch = RegExp(
        r'\b(QAR|UGX|USD|AED|SAR|KES|TZS|EUR|GBP)\b',
        caseSensitive: false,
      ).firstMatch(str);
      final detectedCurr = currMatch != null
          ? currMatch.group(1)!.toUpperCase()
          : defaultCurrency;
      final numericOnly = str.replaceAll(RegExp(r'[^0-9.-]'), '');
      final parsed = double.tryParse(numericOnly) ?? 0.0;
      return _CoercedValue(
        Money(amount: parsed, currencyCode: detectedCurr),
        str != numericOnly,
      );
    }
    if (field == CanonicalField.quantity) {
      if (rawVal is num) return _CoercedValue(rawVal.toDouble(), false);
      final cleaned = rawVal.toString().replaceAll(RegExp(r'[^0-9.-]'), '');
      return _CoercedValue(double.tryParse(cleaned) ?? 0.0, true);
    }
    final cleanText = rawVal.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    return _CoercedValue(cleanText, cleanText != rawVal.toString());
  }

  static dynamic _extractExcelCellValue(xl.CellValue? val) {
    if (val == null) return null;
    return switch (val) {
      xl.TextCellValue v => v.value.toString(),
      xl.IntCellValue v => v.value,
      xl.DoubleCellValue v => v.value,
      xl.BoolCellValue v => v.value,
      xl.DateCellValue v => DateTime(v.year, v.month, v.day),
      xl.DateTimeCellValue v => DateTime(
        v.year,
        v.month,
        v.day,
        v.hour,
        v.minute,
        v.second,
      ),
      _ => val.toString(),
    };
  }

  static int _findHeaderRowIndex(List<List> rows) {
    int bestIdx = 0;
    int bestScore = -1;
    final limit = rows.length < 6 ? rows.length : 6;
    for (int i = 0; i < limit; i++) {
      final nonEmpty = rows[i]
          .where((c) => c != null && c.toString().trim().isNotEmpty)
          .length;
      if (nonEmpty > bestScore) {
        bestScore = nonEmpty;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  static String _detectDelimiter(String headerLine) {
    final commas = ','.allMatches(headerLine).length;
    final semis = ';'.allMatches(headerLine).length;
    final tabs = '\t'.allMatches(headerLine).length;
    if (tabs >= commas && tabs >= semis && tabs > 0) return '\t';
    if (semis > commas) return ';';
    return ',';
  }

  static List _splitDelimitedLine(String line, String delimiter) {
    final result = [];
    final buf = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == delimiter && !inQuotes) {
        result.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    result.add(buf.toString().trim());
    return result;
  }
}

class _CoercedValue {
  final dynamic value;
  final bool wasNormalized;
  const _CoercedValue(this.value, this.wasNormalized);
}
