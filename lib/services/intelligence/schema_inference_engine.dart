import '../../core/governance/tenant_data_context.dart';
import '../../core/ontology/business_ontology.dart';
import 'unified_dataset.dart';

class ColumnMappingCandidate {
  final String rawHeader;
  final CanonicalField? inferredField;
  final InferredColumnType inferredType;
  final double confidence; // 0.0 to 1.0
  final String matchReason;

  const ColumnMappingCandidate({
    required this.rawHeader,
    required this.inferredField,
    required this.inferredType,
    required this.confidence,
    required this.matchReason,
  });
}

class DetectedBusinessModel {
  final String primaryDomain; // e.g., 'POS_SALES', 'INVENTORY_CATALOG', 'EXPENSE_LEDGER', 'PROCUREMENT', 'MIXED_ERP'
  final double overallConfidence;
  final List<ColumnMappingCandidate> candidates;
  final Map<String, CanonicalField> confirmedMappings;
  final List<String> unmappedHeaders;

  const DetectedBusinessModel({
    required this.primaryDomain,
    required this.overallConfidence,
    required this.candidates,
    required this.confirmedMappings,
    required this.unmappedHeaders,
  });
}

class SchemaInferenceEngine {
  static DetectedBusinessModel inferSchema({
    required TenantDataContext tenant,
    required List<String> headers,
    required List<List<dynamic>> sampleRows,
    Map<String, CanonicalField> manualOverrides = const {},
  }) {
    tenant.assertFeatureEnabled(TmgIntelligenceFeature.schemaInference);

    final candidates = <ColumnMappingCandidate>[];
    final confirmed = <String, CanonicalField>{};
    final unmapped = <String>[];
    final usedFields = <CanonicalField>{};

    for (int colIdx = 0; colIdx < headers.length; colIdx++) {
      final raw = headers[colIdx].trim();
      if (raw.isEmpty) continue;

      final samples = sampleRows
          .map((r) => colIdx < r.length ? r[colIdx] : null)
          .where((v) => v != null && v.toString().trim().isNotEmpty)
          .take(25)
          .toList();

      final colType = _sniffColumnType(raw, samples);

      if (manualOverrides.containsKey(raw)) {
        final forced = manualOverrides[raw]!;
        usedFields.add(forced);
        confirmed[raw] = forced;
        candidates.add(
          ColumnMappingCandidate(
            rawHeader: raw,
            inferredField: forced,
            inferredType: colType,
            confidence: 1.0,
            matchReason: 'Confirmed by user mapping override',
          ),
        );
        continue;
      }

      final match = _matchHeaderToOntology(raw, colType, samples, usedFields);
      if (match != null && match.confidence >= 0.55) {
        usedFields.add(match.field);
        confirmed[raw] = match.field;
        candidates.add(
          ColumnMappingCandidate(
            rawHeader: raw,
            inferredField: match.field,
            inferredType: colType,
            confidence: match.confidence,
            matchReason: match.reason,
          ),
        );
      } else {
        unmapped.add(raw);
        candidates.add(
          ColumnMappingCandidate(
            rawHeader: raw,
            inferredField: null,
            inferredType: colType,
            confidence: 0.0,
            matchReason: 'Preserved as custom dimension attribute',
          ),
        );
      }
    }

    final mappedFields = confirmed.values.toSet();
    final domain = _classifyDomain(mappedFields);
    final avgConf = candidates.where((c) => c.inferredField != null).isEmpty
        ? 0.0
        : candidates
                  .where((c) => c.inferredField != null)
                  .fold<double>(0.0, (s, c) => s + c.confidence) /
              candidates.where((c) => c.inferredField != null).length;

    return DetectedBusinessModel(
      primaryDomain: domain,
      overallConfidence: double.parse(avgConf.toStringAsFixed(2)),
      candidates: candidates,
      confirmedMappings: confirmed,
      unmappedHeaders: unmapped,
    );
  }

  static _OntologyMatch? _matchHeaderToOntology(
    String rawHeader,
    InferredColumnType colType,
    List<dynamic> samples,
    Set<CanonicalField> alreadyUsed,
  ) {
    final normalized = rawHeader
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    _OntologyMatch? best;

    for (final entry in CanonicalField.standardAliases.entries) {
      final field = entry.key;
      if (alreadyUsed.contains(field)) continue;
      if (normalized == field.canonicalKey.toLowerCase()) {
        return _OntologyMatch(field, 0.99, 'Exact canonical ontology match');
      }
      for (final alias in entry.value) {
        double score = 0.0;
        String reason = '';
        if (normalized == alias) {
          score = 0.94;
          reason = 'Exact alias match ("$alias")';
        } else if (normalized.split(' ').contains(alias) ||
            alias.split(' ').every((w) => normalized.contains(w))) {
          score = 0.80;
          reason = 'Token match ("$alias")';
        } else if (normalized.contains(alias) && alias.length >= 3) {
          score = 0.68;
          reason = 'Substring alias match ("$alias")';
        }
        if (score > 0) {
          score = _adjustConfidenceByType(field, colType, score);
          if (best == null || score > best.confidence) {
            best = _OntologyMatch(field, score, reason);
          }
        }
      }
    }
    return best;
  }

  static double _adjustConfidenceByType(
    CanonicalField field,
    InferredColumnType colType,
    double baseScore,
  ) {
    final expectsMoney = {
      CanonicalField.revenue,
      CanonicalField.expense,
      CanonicalField.cogs,
      CanonicalField.tax,
      CanonicalField.discount,
    }.contains(field);
    if (field == CanonicalField.transactionDate &&
        colType != InferredColumnType.date) {
      return baseScore * 0.55;
    }
    if (expectsMoney &&
        (colType == InferredColumnType.money ||
            colType == InferredColumnType.number)) {
      return (baseScore + 0.04).clamp(0.0, 0.99);
    }
    if (expectsMoney && colType == InferredColumnType.date) {
      return 0.20;
    }
    return baseScore;
  }

  static InferredColumnType _sniffColumnType(String header, List samples) {
    if (samples.isEmpty) return InferredColumnType.text;
    int dateHits = 0;
    int moneyHits = 0;
    int numHits = 0;
    for (final s in samples) {
      if (s is DateTime) {
        dateHits++;
        continue;
      }
      final str = s.toString().trim();
      if (RegExp(
            r'^(?:qar|ugx|usd|aed|sar|kes|tzs|eur|gbp|\$|€|£)\s*[-+]?[0-9,.]+$',
            caseSensitive: false,
          ).hasMatch(str) ||
          RegExp(
            r'^[-+]?[0-9,.]+\s*(?:qar|ugx|usd|aed|sar|kes|tzs)$',
            caseSensitive: false,
          ).hasMatch(str)) {
        moneyHits++;
        continue;
      }
      final cleanNum = str.replaceAll(',', '');
      if (double.tryParse(cleanNum) != null) {
        numHits++;
        continue;
      }
      if (DateTime.tryParse(str) != null ||
          RegExp(r'^\d{1,2}[/-]\d{1,2}[/-]\d{2,4}').hasMatch(str)) {
        dateHits++;
      }
    }
    final n = samples.length;
    if (dateHits / n >= 0.6) return InferredColumnType.date;
    if (moneyHits / n >= 0.5) return InferredColumnType.money;
    if ((numHits + moneyHits) / n >= 0.7) {
      final hLower = header.toLowerCase();
      if (hLower.contains('id') ||
          hLower.contains('code') ||
          hLower.contains('sku') ||
          hLower.contains('phone')) {
        return InferredColumnType.identifier;
      }
      return InferredColumnType.number;
    }
    return InferredColumnType.text;
  }

  static String _classifyDomain(Set fields) {
    final hasRev = fields.contains(CanonicalField.revenue);
    final hasExp = fields.contains(CanonicalField.expense);
    final hasProd =
        fields.contains(CanonicalField.product) ||
        fields.contains(CanonicalField.sku);
    final hasPo =
        fields.contains(CanonicalField.purchaseOrder) ||
        fields.contains(CanonicalField.supplier);
    if (hasRev && hasExp && hasProd) return 'MIXED_ERP';
    if (hasRev) return 'POS_SALES';
    if (hasPo) return 'PROCUREMENT';
    if (hasExp) return 'EXPENSE_LEDGER';
    if (hasProd) return 'INVENTORY_CATALOG';
    return 'GENERAL_OPERATIONS';
  }
}

class _OntologyMatch {
  final CanonicalField field;
  final double confidence;
  final String reason;
  const _OntologyMatch(this.field, this.confidence, this.reason);
}
