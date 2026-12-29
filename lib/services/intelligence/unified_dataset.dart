import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/business_ontology.dart';
import '../../core/ontology/money.dart';

enum IngestedSourceFormat { csv, xlsx, xls, json, internalStore }

enum InferredColumnType { date, money, number, text, identifier }

class DataQualityIssue {
  final int rowIndex;
  final String columnName;
  final String severity; // 'INFO', 'WARNING', 'CLEANED'
  final String message;

  const DataQualityIssue({
    required this.rowIndex,
    required this.columnName,
    required this.severity,
    required this.message,
  });
}

class DataQualityReport {
  final int rawRowCount;
  final int cleanRowCount;
  final int emptyRowsDropped;
  final int duplicateRowsDropped;
  final int valuesNormalizedCount;
  final double completenessPercent;
  final List<DataQualityIssue> issues;

  const DataQualityReport({
    required this.rawRowCount,
    required this.cleanRowCount,
    required this.emptyRowsDropped,
    required this.duplicateRowsDropped,
    required this.valuesNormalizedCount,
    required this.completenessPercent,
    this.issues = const [],
  });
}

class UnifiedRecord {
  final int sourceRowNumber;
  final String sheetName;
  final Map<CanonicalField, dynamic> canonicalValues;
  final Map<String, dynamic> unmappedAttributes;

  const UnifiedRecord({
    required this.sourceRowNumber,
    required this.sheetName,
    required this.canonicalValues,
    this.unmappedAttributes = const {},
  });

  DateTime? get transactionDate =>
      canonicalValues[CanonicalField.transactionDate] as DateTime?;
  Money? get revenue => canonicalValues[CanonicalField.revenue] as Money?;
  Money? get expense => canonicalValues[CanonicalField.expense] as Money?;
  Money? get cogs => canonicalValues[CanonicalField.cogs] as Money?;
  Money? get tax => canonicalValues[CanonicalField.tax] as Money?;
  Money? get discount => canonicalValues[CanonicalField.discount] as Money?;
  double? get quantity =>
      (canonicalValues[CanonicalField.quantity] as num?)?.toDouble();
  String? get product => canonicalValues[CanonicalField.product]?.toString();
  String? get sku => canonicalValues[CanonicalField.sku]?.toString();
  String? get category => canonicalValues[CanonicalField.category]?.toString();
  String? get customer => canonicalValues[CanonicalField.customer]?.toString();
  String? get supplier => canonicalValues[CanonicalField.supplier]?.toString();
  String? get employee => canonicalValues[CanonicalField.employee]?.toString();
  String? get branch => canonicalValues[CanonicalField.branch]?.toString();
  String? get invoice => canonicalValues[CanonicalField.invoice]?.toString();
  String? get paymentMethod =>
      canonicalValues[CanonicalField.paymentMethod]?.toString();
}

class UnifiedDataset {
  final String datasetId;
  final String businessId;
  final String workspaceId;
  final String sourceName;
  final IngestedSourceFormat sourceFormat;
  final String currencyCode;
  final DateTime ingestedAtUtc;
  final List<String> rawHeaders;
  final Map<String, CanonicalField> columnMappings;
  final List<UnifiedRecord> records;
  final DataQualityReport qualityReport;

  const UnifiedDataset({
    required this.datasetId,
    required this.businessId,
    required this.workspaceId,
    required this.sourceName,
    required this.sourceFormat,
    required this.currencyCode,
    required this.ingestedAtUtc,
    required this.rawHeaders,
    required this.columnMappings,
    required this.records,
    required this.qualityReport,
  });

  factory UnifiedDataset.empty({
    required TenantDataContext tenant,
    required String sourceName,
    required IngestedSourceFormat format,
  }) {
    tenant.assertValidBoundary();
    return UnifiedDataset(
      datasetId: 'DS-${DateTime.now().millisecondsSinceEpoch}',
      businessId: tenant.businessId,
      workspaceId: tenant.workspaceId,
      sourceName: sourceName,
      sourceFormat: format,
      currencyCode: tenant.currencyCode,
      ingestedAtUtc: DateTime.now().toUtc(),
      rawHeaders: const [],
      columnMappings: const {},
      records: const [],
      qualityReport: const DataQualityReport(
        rawRowCount: 0,
        cleanRowCount: 0,
        emptyRowsDropped: 0,
        duplicateRowsDropped: 0,
        valuesNormalizedCount: 0,
        completenessPercent: 100.0,
      ),
    );
  }
}
