import '../governance/tenant_data_context.dart';
import '../ontology/money.dart';

/// TMG Intelligence Platform Blueprint v1.0 — Stream A (P3): Jurisdiction Tax Engine
class JurisdictionTaxProfile {
  final String countryCode;
  final String countryName;
  final String taxAuthorityName;
  final String vatLabel;
  final double
  standardVatRate; // e.g., 0.00 for QA, 0.05 for AE, 0.15 for SA, 0.18 for UG
  final double withholdingTaxRate; // e.g., 0.00 for QA/AE, 0.06 for UG
  final bool requiresZReport;

  const JurisdictionTaxProfile({
    required this.countryCode,
    required this.countryName,
    required this.taxAuthorityName,
    required this.vatLabel,
    required this.standardVatRate,
    required this.withholdingTaxRate,
    this.requiresZReport = true,
  });
}

class TaxComputationResult {
  final Money grossSales;
  final Money outputVat;
  final Money withholdingProvision;
  final Money netSalesAfterTax;
  final JurisdictionTaxProfile profile;

  const TaxComputationResult({
    required this.grossSales,
    required this.outputVat,
    required this.withholdingProvision,
    required this.netSalesAfterTax,
    required this.profile,
  });
}

class JurisdictionTaxEngine {
  static const Map<String, JurisdictionTaxProfile> _profiles = {
    'QA': JurisdictionTaxProfile(
      countryCode: 'QA',
      countryName: 'Qatar',
      taxAuthorityName: 'General Tax Authority (GTA)',
      vatLabel: 'VAT (0% Standard)',
      standardVatRate: 0.00,
      withholdingTaxRate: 0.00,
      requiresZReport: false,
    ),
    'AE': JurisdictionTaxProfile(
      countryCode: 'AE',
      countryName: 'United Arab Emirates',
      taxAuthorityName: 'Federal Tax Authority (FTA)',
      vatLabel: 'UAE VAT (5%)',
      standardVatRate: 0.05,
      withholdingTaxRate: 0.00,
    ),
    'SA': JurisdictionTaxProfile(
      countryCode: 'SA',
      countryName: 'Saudi Arabia',
      taxAuthorityName: 'ZATCA',
      vatLabel: 'KSA VAT (15%)',
      standardVatRate: 0.15,
      withholdingTaxRate: 0.00,
    ),
    'UG': JurisdictionTaxProfile(
      countryCode: 'UG',
      countryName: 'Uganda',
      taxAuthorityName: 'Uganda Revenue Authority (URA)',
      vatLabel: 'URA Output VAT (18%)',
      standardVatRate: 0.18,
      withholdingTaxRate: 0.06,
    ),
    'KE': JurisdictionTaxProfile(
      countryCode: 'KE',
      countryName: 'Kenya',
      taxAuthorityName: 'Kenya Revenue Authority (KRA)',
      vatLabel: 'KRA VAT (16%)',
      standardVatRate: 0.16,
      withholdingTaxRate: 0.05,
    ),
    'TZ': JurisdictionTaxProfile(
      countryCode: 'TZ',
      countryName: 'Tanzania',
      taxAuthorityName: 'Tanzania Revenue Authority (TRA)',
      vatLabel: 'TRA VAT (18%)',
      standardVatRate: 0.18,
      withholdingTaxRate: 0.05,
    ),
    'GB': JurisdictionTaxProfile(
      countryCode: 'GB',
      countryName: 'United Kingdom',
      taxAuthorityName: 'HMRC',
      vatLabel: 'UK VAT (20%)',
      standardVatRate: 0.20,
      withholdingTaxRate: 0.00,
    ),
  };

  static JurisdictionTaxProfile resolveProfile({
    required TenantDataContext tenant,
    double? customVatOverride,
    double? customWhtOverride,
  }) {
    tenant.assertValidBoundary();
    final code = tenant.countryCode.trim().toUpperCase();
    final base =
        _profiles[code] ??
        JurisdictionTaxProfile(
          countryCode: code.isEmpty ? 'INTL' : code,
          countryName: 'International',
          taxAuthorityName: 'Local Tax Authority',
          vatLabel: 'Standard Tax',
          standardVatRate: 0.0,
          withholdingTaxRate: 0.0,
          requiresZReport: false,
        );
    if (customVatOverride == null && customWhtOverride == null) return base;
    return JurisdictionTaxProfile(
      countryCode: base.countryCode,
      countryName: base.countryName,
      taxAuthorityName: base.taxAuthorityName,
      vatLabel: customVatOverride != null
          ? 'Custom Tax (${(customVatOverride * 100).toStringAsFixed(1)}%)'
          : base.vatLabel,
      standardVatRate: customVatOverride ?? base.standardVatRate,
      withholdingTaxRate: customWhtOverride ?? base.withholdingTaxRate,
      requiresZReport: base.requiresZReport,
    );
  }

  static TaxComputationResult compute({
    required TenantDataContext tenant,
    required Money grossSales,
    double? customVatOverride,
    double? customWhtOverride,
  }) {
    final profile = resolveProfile(
      tenant: tenant,
      customVatOverride: customVatOverride,
      customWhtOverride: customWhtOverride,
    );
    final vat = grossSales.scale(profile.standardVatRate);
    final wht = grossSales.scale(profile.withholdingTaxRate);
    final net = grossSales - vat - wht;
    return TaxComputationResult(
      grossSales: grossSales,
      outputVat: vat,
      withholdingProvision: wht,
      netSalesAfterTax: net,
      profile: profile,
    );
  }
}
