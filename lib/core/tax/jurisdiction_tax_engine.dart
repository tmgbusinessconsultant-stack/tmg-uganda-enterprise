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
    'RW': JurisdictionTaxProfile(
      countryCode: 'RW',
      countryName: 'Rwanda',
      taxAuthorityName: 'Rwanda Revenue Authority (RRA)',
      vatLabel: 'RRA VAT (18%)',
      standardVatRate: 0.180,
      withholdingTaxRate: 0.150,
    ),
    'NG': JurisdictionTaxProfile(
      countryCode: 'NG',
      countryName: 'Nigeria',
      taxAuthorityName: 'Federal Inland Revenue Service (FIRS)',
      vatLabel: 'FIRS VAT (7.5%)',
      standardVatRate: 0.075,
      withholdingTaxRate: 0.050,
    ),
    'ZA': JurisdictionTaxProfile(
      countryCode: 'ZA',
      countryName: 'South Africa',
      taxAuthorityName: 'SARS',
      vatLabel: 'SARS VAT (15%)',
      standardVatRate: 0.150,
      withholdingTaxRate: 0.000,
    ),
    'GH': JurisdictionTaxProfile(
      countryCode: 'GH',
      countryName: 'Ghana',
      taxAuthorityName: 'Ghana Revenue Authority (GRA)',
      vatLabel: 'GRA VAT (15%)',
      standardVatRate: 0.150,
      withholdingTaxRate: 0.050,
    ),
    'ET': JurisdictionTaxProfile(
      countryCode: 'ET',
      countryName: 'Ethiopia',
      taxAuthorityName: 'Ministry of Revenues',
      vatLabel: 'VAT (15%)',
      standardVatRate: 0.150,
      withholdingTaxRate: 0.020,
    ),
    'EG': JurisdictionTaxProfile(
      countryCode: 'EG',
      countryName: 'Egypt',
      taxAuthorityName: 'Egyptian Tax Authority',
      vatLabel: 'VAT (14%)',
      standardVatRate: 0.140,
      withholdingTaxRate: 0.010,
    ),
    'MA': JurisdictionTaxProfile(
      countryCode: 'MA',
      countryName: 'Morocco',
      taxAuthorityName: 'Direction Generale des Impots',
      vatLabel: 'VAT (20%)',
      standardVatRate: 0.200,
      withholdingTaxRate: 0.000,
    ),
    'KW': JurisdictionTaxProfile(
      countryCode: 'KW',
      countryName: 'Kuwait',
      taxAuthorityName: 'Ministry of Finance',
      vatLabel: 'No VAT (0%)',
      standardVatRate: 0.000,
      withholdingTaxRate: 0.000,
    ),
    'OM': JurisdictionTaxProfile(
      countryCode: 'OM',
      countryName: 'Oman',
      taxAuthorityName: 'Oman Tax Authority',
      vatLabel: 'VAT (5%)',
      standardVatRate: 0.050,
      withholdingTaxRate: 0.000,
    ),
    'BH': JurisdictionTaxProfile(
      countryCode: 'BH',
      countryName: 'Bahrain',
      taxAuthorityName: 'National Bureau for Revenue',
      vatLabel: 'VAT (10%)',
      standardVatRate: 0.100,
      withholdingTaxRate: 0.000,
    ),
    'JO': JurisdictionTaxProfile(
      countryCode: 'JO',
      countryName: 'Jordan',
      taxAuthorityName: 'Income and Sales Tax Dept',
      vatLabel: 'Sales Tax (16%)',
      standardVatRate: 0.160,
      withholdingTaxRate: 0.000,
    ),
    'IN': JurisdictionTaxProfile(
      countryCode: 'IN',
      countryName: 'India',
      taxAuthorityName: 'GST Council',
      vatLabel: 'GST (18%)',
      standardVatRate: 0.180,
      withholdingTaxRate: 0.020,
    ),
    'PK': JurisdictionTaxProfile(
      countryCode: 'PK',
      countryName: 'Pakistan',
      taxAuthorityName: 'FBR',
      vatLabel: 'Sales Tax (18%)',
      standardVatRate: 0.180,
      withholdingTaxRate: 0.045,
    ),
    'BD': JurisdictionTaxProfile(
      countryCode: 'BD',
      countryName: 'Bangladesh',
      taxAuthorityName: 'National Board of Revenue',
      vatLabel: 'VAT (15%)',
      standardVatRate: 0.150,
      withholdingTaxRate: 0.050,
    ),
    'LK': JurisdictionTaxProfile(
      countryCode: 'LK',
      countryName: 'Sri Lanka',
      taxAuthorityName: 'Inland Revenue Dept',
      vatLabel: 'VAT (18%)',
      standardVatRate: 0.180,
      withholdingTaxRate: 0.000,
    ),
    'NP': JurisdictionTaxProfile(
      countryCode: 'NP',
      countryName: 'Nepal',
      taxAuthorityName: 'Inland Revenue Dept',
      vatLabel: 'VAT (13%)',
      standardVatRate: 0.130,
      withholdingTaxRate: 0.015,
    ),
    'SG': JurisdictionTaxProfile(
      countryCode: 'SG',
      countryName: 'Singapore',
      taxAuthorityName: 'IRAS',
      vatLabel: 'GST (9%)',
      standardVatRate: 0.090,
      withholdingTaxRate: 0.000,
    ),
    'MY': JurisdictionTaxProfile(
      countryCode: 'MY',
      countryName: 'Malaysia',
      taxAuthorityName: 'Royal Malaysian Customs',
      vatLabel: 'SST (8%)',
      standardVatRate: 0.080,
      withholdingTaxRate: 0.000,
    ),
    'ID': JurisdictionTaxProfile(
      countryCode: 'ID',
      countryName: 'Indonesia',
      taxAuthorityName: 'Directorate General of Taxes',
      vatLabel: 'VAT (11%)',
      standardVatRate: 0.110,
      withholdingTaxRate: 0.020,
    ),
    'PH': JurisdictionTaxProfile(
      countryCode: 'PH',
      countryName: 'Philippines',
      taxAuthorityName: 'Bureau of Internal Revenue',
      vatLabel: 'VAT (12%)',
      standardVatRate: 0.120,
      withholdingTaxRate: 0.020,
    ),
    'VN': JurisdictionTaxProfile(
      countryCode: 'VN',
      countryName: 'Vietnam',
      taxAuthorityName: 'General Dept of Taxation',
      vatLabel: 'VAT (10%)',
      standardVatRate: 0.100,
      withholdingTaxRate: 0.000,
    ),
    'TH': JurisdictionTaxProfile(
      countryCode: 'TH',
      countryName: 'Thailand',
      taxAuthorityName: 'Revenue Department',
      vatLabel: 'VAT (7%)',
      standardVatRate: 0.070,
      withholdingTaxRate: 0.030,
    ),
    'JP': JurisdictionTaxProfile(
      countryCode: 'JP',
      countryName: 'Japan',
      taxAuthorityName: 'National Tax Agency',
      vatLabel: 'Consumption Tax (10%)',
      standardVatRate: 0.100,
      withholdingTaxRate: 0.000,
    ),
    'KR': JurisdictionTaxProfile(
      countryCode: 'KR',
      countryName: 'South Korea',
      taxAuthorityName: 'National Tax Service',
      vatLabel: 'VAT (10%)',
      standardVatRate: 0.100,
      withholdingTaxRate: 0.000,
    ),
    'CN': JurisdictionTaxProfile(
      countryCode: 'CN',
      countryName: 'China',
      taxAuthorityName: 'State Taxation Administration',
      vatLabel: 'VAT (13%)',
      standardVatRate: 0.130,
      withholdingTaxRate: 0.000,
    ),
    'AU': JurisdictionTaxProfile(
      countryCode: 'AU',
      countryName: 'Australia',
      taxAuthorityName: 'ATO',
      vatLabel: 'GST (10%)',
      standardVatRate: 0.100,
      withholdingTaxRate: 0.000,
    ),
    'NZ': JurisdictionTaxProfile(
      countryCode: 'NZ',
      countryName: 'New Zealand',
      taxAuthorityName: 'Inland Revenue',
      vatLabel: 'GST (15%)',
      standardVatRate: 0.150,
      withholdingTaxRate: 0.000,
    ),
    'US': JurisdictionTaxProfile(
      countryCode: 'US',
      countryName: 'United States',
      taxAuthorityName: 'State Tax Authorities',
      vatLabel: 'Sales Tax (varies by state)',
      standardVatRate: 0.000,
      withholdingTaxRate: 0.000,
    ),
    'CA': JurisdictionTaxProfile(
      countryCode: 'CA',
      countryName: 'Canada',
      taxAuthorityName: 'Canada Revenue Agency',
      vatLabel: 'GST (5%)',
      standardVatRate: 0.050,
      withholdingTaxRate: 0.000,
    ),
    'MX': JurisdictionTaxProfile(
      countryCode: 'MX',
      countryName: 'Mexico',
      taxAuthorityName: 'SAT',
      vatLabel: 'IVA (16%)',
      standardVatRate: 0.160,
      withholdingTaxRate: 0.000,
    ),
    'CO': JurisdictionTaxProfile(
      countryCode: 'CO',
      countryName: 'Colombia',
      taxAuthorityName: 'DIAN',
      vatLabel: 'IVA (19%)',
      standardVatRate: 0.190,
      withholdingTaxRate: 0.025,
    ),
    'CL': JurisdictionTaxProfile(
      countryCode: 'CL',
      countryName: 'Chile',
      taxAuthorityName: 'SII',
      vatLabel: 'IVA (19%)',
      standardVatRate: 0.190,
      withholdingTaxRate: 0.000,
    ),
    'PE': JurisdictionTaxProfile(
      countryCode: 'PE',
      countryName: 'Peru',
      taxAuthorityName: 'SUNAT',
      vatLabel: 'IGV (18%)',
      standardVatRate: 0.180,
      withholdingTaxRate: 0.030,
    ),
    'AR': JurisdictionTaxProfile(
      countryCode: 'AR',
      countryName: 'Argentina',
      taxAuthorityName: 'ARCA',
      vatLabel: 'IVA (21%)',
      standardVatRate: 0.210,
      withholdingTaxRate: 0.000,
    ),
    'DE': JurisdictionTaxProfile(
      countryCode: 'DE',
      countryName: 'Germany',
      taxAuthorityName: 'Finanzamt',
      vatLabel: 'MwSt (19%)',
      standardVatRate: 0.190,
      withholdingTaxRate: 0.000,
    ),
    'FR': JurisdictionTaxProfile(
      countryCode: 'FR',
      countryName: 'France',
      taxAuthorityName: 'DGFiP',
      vatLabel: 'TVA (20%)',
      standardVatRate: 0.200,
      withholdingTaxRate: 0.000,
    ),
    'ES': JurisdictionTaxProfile(
      countryCode: 'ES',
      countryName: 'Spain',
      taxAuthorityName: 'Agencia Tributaria',
      vatLabel: 'IVA (21%)',
      standardVatRate: 0.210,
      withholdingTaxRate: 0.000,
    ),
    'IT': JurisdictionTaxProfile(
      countryCode: 'IT',
      countryName: 'Italy',
      taxAuthorityName: 'Agenzia delle Entrate',
      vatLabel: 'IVA (22%)',
      standardVatRate: 0.220,
      withholdingTaxRate: 0.000,
    ),
    'NL': JurisdictionTaxProfile(
      countryCode: 'NL',
      countryName: 'Netherlands',
      taxAuthorityName: 'Belastingdienst',
      vatLabel: 'BTW (21%)',
      standardVatRate: 0.210,
      withholdingTaxRate: 0.000,
    ),
    'IE': JurisdictionTaxProfile(
      countryCode: 'IE',
      countryName: 'Ireland',
      taxAuthorityName: 'Revenue Commissioners',
      vatLabel: 'VAT (23%)',
      standardVatRate: 0.230,
      withholdingTaxRate: 0.000,
    ),
    'PL': JurisdictionTaxProfile(
      countryCode: 'PL',
      countryName: 'Poland',
      taxAuthorityName: 'Krajowa Administracja Skarbowa',
      vatLabel: 'VAT (23%)',
      standardVatRate: 0.230,
      withholdingTaxRate: 0.000,
    ),
    'TR': JurisdictionTaxProfile(
      countryCode: 'TR',
      countryName: 'Turkey',
      taxAuthorityName: 'Revenue Administration',
      vatLabel: 'KDV (20%)',
      standardVatRate: 0.200,
      withholdingTaxRate: 0.000,
    ),
  };

  /// UI label lookup without a tenant context. Unknown = 0% standard tax.
  static JurisdictionTaxProfile profileForCode(String code) =>
      _profiles[code.trim().toUpperCase()] ??
      JurisdictionTaxProfile(
        countryCode: code.trim().isEmpty ? 'INTL' : code.trim().toUpperCase(),
        countryName: 'International',
        taxAuthorityName: 'Local Tax Authority',
        vatLabel: 'Standard Tax',
        standardVatRate: 0.0,
        withholdingTaxRate: 0.0,
        requiresZReport: false,
      );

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
