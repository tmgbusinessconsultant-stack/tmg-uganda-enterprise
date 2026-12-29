import 'business_types.dart';
import '../forms/industry_form_metadata.dart';

class IndustryDashboardProfile {
  final BusinessType sector;
  final String executiveHeadline;
  final List<String> primaryKpis;
  final List<String> priorityAlerts;
  final List<String> recommendedReports;
  const IndustryDashboardProfile({
    required this.sector,
    required this.executiveHeadline,
    required this.primaryKpis,
    required this.priorityAlerts,
    required this.recommendedReports,
  });
}

class IndustryDashboardRegistry {
  static IndustryDashboardProfile profileFor(BusinessType sector) {
    final cfg =
        BusinessTypeConfig.configs[sector] ??
        BusinessTypeConfig.configs[BusinessType.retail]!;
    final formSchema = IndustryFormMetadataRegistry.schemaFor(sector);
    final alerts = <String>[
      if (cfg.trackExpiry) '30/7/1-Day Expiry Risk Monitor',
      if (cfg.trackBatchNumber) 'Batch & Lot Traceability Audit',
      if (cfg.defaultTrackStock) 'Low-Stock & Dead-Stock Velocity',
      if (cfg.trackWorkerCommission) 'Staff Commission & Utilization',
      'Net Margin vs. Sector Median Benchmark',
    ];
    final reports = <String>[
      '${cfg.title} Executive P&L Statement',
      '${cfg.itemLabel} Velocity & Margin Matrix',
      if (formSchema.complianceFields.isNotEmpty)
        'Sector Regulatory & Compliance Audit',
      'Power BI & Multi-Branch Export Pack',
    ];
    return IndustryDashboardProfile(
      sector: sector,
      executiveHeadline: '${cfg.title} Command Center',
      primaryKpis: List<String>.from(cfg.consultingKPIs),
      priorityAlerts: alerts,
      recommendedReports: reports,
    );
  }
}
