// TMG Intelligence Platform Blueprint v1.0 — Layer 0: Governance & Security Fabric
// Contracts 3 & 5: Multi-Tenant Data Boundary + Enterprise Feature Flag Governance

enum TmgIntelligenceFeature {
  autoEtl('auto_etl', 'Autonomous Excel/CSV Data Fabric'),
  schemaInference('schema_inference', 'AI Schema & Ontology Mapper'),
  businessGraph('business_graph', 'Cross-Module Business Knowledge Graph'),
  interactiveCrossFilter(
    'interactive_cross_filter',
    'Interactive Cross-Filtering & Heatmaps',
  ),
  aiAnalyst2('ai_analyst_2', 'Root-Cause & Leak Detection AI 2.0'),
  forecastEngine('forecast_engine', '30/60/90/365-Day Predictive Forecasting'),
  ceoCockpit('ceo_cockpit', 'Role-Scoped Executive Cockpit'),
  autonomousBriefings(
    'autonomous_briefings',
    '06:00 Autonomous WhatsApp/Email Briefings',
  );

  final String key;
  final String label;
  const TmgIntelligenceFeature(this.key, this.label);
}

class IntelligenceFeatureFlags {
  final Set<TmgIntelligenceFeature> enabledFeatures;

  const IntelligenceFeatureFlags(this.enabledFeatures);

  factory IntelligenceFeatureFlags.forPlan(String planName) {
    final normalized = planName.trim().toLowerCase();
    if (normalized.contains('enterprise')) {
      return IntelligenceFeatureFlags(TmgIntelligenceFeature.values.toSet());
    }
    if (normalized.contains('business')) {
      return const IntelligenceFeatureFlags({
        TmgIntelligenceFeature.autoEtl,
        TmgIntelligenceFeature.schemaInference,
        TmgIntelligenceFeature.businessGraph,
        TmgIntelligenceFeature.interactiveCrossFilter,
        TmgIntelligenceFeature.aiAnalyst2,
      });
    }
    // Starter / Free tier
    return const IntelligenceFeatureFlags({
      TmgIntelligenceFeature.interactiveCrossFilter,
    });
  }

  bool isEnabled(TmgIntelligenceFeature feature) =>
      enabledFeatures.contains(feature);
}

class TenantDataContext {
  final String businessId;
  final String workspaceId;
  final String branchScope; // 'ALL' or specific branchId
  final String
  countryCode; // ISO 3166-1 alpha-2 (e.g., 'QA', 'UG', 'AE', 'SA', 'KE')
  final String currencyCode; // ISO 4217 (e.g., 'QAR', 'UGX', 'USD', 'AED')
  final String actorRole; // 'BOARD', 'CEO', 'BOSS', 'REGIONAL_MANAGER', 'BRANCH_MANAGER', 'WORKER'
  final IntelligenceFeatureFlags featureFlags;

  const TenantDataContext({
    required this.businessId,
    required this.workspaceId,
    this.branchScope = 'ALL',
    required this.countryCode,
    required this.currencyCode,
    this.actorRole = 'CEO',
    required this.featureFlags,
  });

  void assertValidBoundary() {
    if (businessId.trim().isEmpty || workspaceId.trim().isEmpty) {
      throw StateError(
        'Layer 0 Security Violation: TenantDataContext requires non-empty businessId and workspaceId.',
      );
    }
  }

  void assertFeatureEnabled(TmgIntelligenceFeature feature) {
    assertValidBoundary();
    if (!featureFlags.isEnabled(feature)) {
      throw UnsupportedError(
        'Feature "${feature.label}" is not enabled on the current workspace plan.',
      );
    }
  }
}
