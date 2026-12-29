/// TMG Intelligence Platform Blueprint v1.0 — Contract 4: Explainable AI Evidence Model
class InsightEvidence {
  final List<String> sourceMetrics;
  final double confidence; // 0.0 to 1.0 (e.g., 0.92 -> 92%)
  final String explanation;
  final Map<String, double> causalDrivers; // e.g., {'Supplier Cost': 0.08, 'Discounts': 0.04, 'Mix': -0.02}

  const InsightEvidence({
    required this.sourceMetrics,
    required this.confidence,
    required this.explanation,
    this.causalDrivers = const {},
  });

  int get confidencePercent => (confidence.clamp(0.0, 1.0) * 100).round();

  String toAuditSummary() {
    final drivers = causalDrivers.entries
        .map(
          (e) =>
              '${e.key}: ${e.value >= 0 ? "+" : ""}${(e.value * 100).toStringAsFixed(1)}%',
        )
        .join(' | ');
    return 'Confidence: $confidencePercent% | $explanation${drivers.isNotEmpty ? " ($drivers)" : ""}';
  }
}
