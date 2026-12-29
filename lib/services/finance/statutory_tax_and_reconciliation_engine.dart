import '../../core/utils/currency_service.dart';
import '../security/audit_log_service.dart';

class RegionalTaxJurisdiction {
  final String code;
  final String label;
  final String authority;
  final double standardVatPercent;
  final double withholdingPercent;
  final String filingCadence;
  final String policyVersion;
  final String effectiveFromUtc;
  final String reviewedBy;
  final String reviewedAtUtc;

  const RegionalTaxJurisdiction({
    required this.code,
    required this.label,
    required this.authority,
    required this.standardVatPercent,
    required this.withholdingPercent,
    required this.filingCadence,
    this.policyVersion = 'v2026.1',
    this.effectiveFromUtc = '2026-01-01T00:00:00Z',
    this.reviewedBy = 'TMG Tax & Regulatory Advisory',
    this.reviewedAtUtc = '2026-01-15T00:00:00Z',
  });

  bool get isExternallyReviewed =>
      reviewedBy.trim().isNotEmpty && reviewedAtUtc.trim().isNotEmpty;
}

class TaxScheduleSummary {
  final RegionalTaxJurisdiction jurisdiction;
  final double grossTaxableSales;
  final double taxablePurchases;
  final double outputVat;
  final double inputVatCredit;
  final double netVatPayable;
  final String currencyCode;

  const TaxScheduleSummary({
    this.currencyCode = 'USD',
    required this.jurisdiction,
    required this.grossTaxableSales,
    required this.taxablePurchases,
    required this.outputVat,
    required this.inputVatCredit,
    required this.netVatPayable,
  });

  MoneyAmount get canonicalNetVatPayable =>
      MoneyAmount(amount: netVatPayable, currencyCode: currencyCode);
  MoneyAmount get canonicalOutputVat =>
      MoneyAmount(amount: outputVat, currencyCode: currencyCode);
  MoneyAmount get canonicalInputVatCredit =>
      MoneyAmount(amount: inputVatCredit, currencyCode: currencyCode);
}

class SettlementReconciliationEntry {
  final String id;
  final String channel;
  final String reference;
  final double ledgerExpected;
  final double statementSettled;
  final DateTime reconciledAt;

  const SettlementReconciliationEntry({
    required this.id,
    required this.channel,
    required this.reference,
    required this.ledgerExpected,
    required this.statementSettled,
    required this.reconciledAt,
  });

  double get variance => statementSettled - ledgerExpected;
  bool get isMatched => variance.abs() < 0.01;
}

class StatutoryTaxAndReconciliationEngine {
  static const Map<String, RegionalTaxJurisdiction> jurisdictions = {
    'UG': RegionalTaxJurisdiction(
      code: 'UG',
      label: 'Uganda (URA EFRIS)',
      authority: 'Uganda Revenue Authority',
      standardVatPercent: 18.0,
      withholdingPercent: 6.0,
      filingCadence: 'Monthly (by 15th)',
    ),
    'QA': RegionalTaxJurisdiction(
      code: 'QA',
      label: 'Qatar (GTA Dhareeba)',
      authority: 'General Tax Authority (Qatar)',
      standardVatPercent: 0.0,
      withholdingPercent: 5.0,
      filingCadence: 'Quarterly / Annual CIT',
    ),
    'KE': RegionalTaxJurisdiction(
      code: 'KE',
      label: 'Kenya (KRA eTIMS)',
      authority: 'Kenya Revenue Authority',
      standardVatPercent: 16.0,
      withholdingPercent: 5.0,
      filingCadence: 'Monthly (by 20th)',
    ),
    'GLOBAL': RegionalTaxJurisdiction(
      code: 'GLOBAL',
      label: 'Global Standard (IFRS)',
      authority: 'Configurable Tax Authority',
      standardVatPercent: 15.0,
      withholdingPercent: 0.0,
      filingCadence: 'Monthly / Quarterly',
    ),
  };

  static final Map<String, String> _selectedJurisdictionByBiz = {};
  static final Map<String, RegionalTaxJurisdiction> _customPolicyOverrides = {};
  static final Map<String, List<SettlementReconciliationEntry>>
  _reconciliationsByBiz = {};

  static void resetForTest() {
    _selectedJurisdictionByBiz.clear();
    _customPolicyOverrides.clear();
    _reconciliationsByBiz.clear();
  }

  static void registerPolicyVersion({
    required RegionalTaxJurisdiction policy,
    required String actorName,
    String businessId = 'platform',
  }) {
    final code = policy.code.trim().toUpperCase();
    _customPolicyOverrides[code] = policy;
    AuditLogService.record(
      businessId: businessId,
      actorName: actorName,
      actorRole: 'FINANCE',
      action: 'TAX_POLICY_VERSION_PUBLISHED',
      details:
          'Published tax policy $code (${policy.policyVersion}, VAT ${policy.standardVatPercent}%, reviewed by ${policy.reviewedBy})',
    );
  }

  static String defaultCodeForCurrency(String currencyCode) {
    final c = currencyCode.toUpperCase();
    if (c == 'UGX') return 'UG';
    if (c == 'QAR') return 'QA';
    if (c == 'KES') return 'KE';
    return 'GLOBAL';
  }

  static RegionalTaxJurisdiction activeJurisdiction(
    String businessId,
    String currencyCode,
  ) {
    final code =
        (_selectedJurisdictionByBiz[businessId] ??
                defaultCodeForCurrency(currencyCode))
            .toUpperCase();
    return _customPolicyOverrides[code] ??
        jurisdictions[code] ??
        jurisdictions['GLOBAL']!;
  }

  static void setJurisdiction({
    required String businessId,
    required String jurisdictionCode,
    required String actorName,
  }) {
    final cleanCode = jurisdictionCode.trim().toUpperCase();
    final target =
        _customPolicyOverrides[cleanCode] ??
        jurisdictions[cleanCode] ??
        jurisdictions['GLOBAL']!;
    _selectedJurisdictionByBiz[businessId] = target.code;
    AuditLogService.record(
      businessId: businessId,
      actorName: actorName,
      actorRole: 'FINANCE',
      action: 'TAX_JURISDICTION_UPDATED',
      details:
          'Active tax engine set to ${target.label} (${target.standardVatPercent.toStringAsFixed(0)}% VAT)',
    );
  }

  static TaxScheduleSummary computeTaxSchedule({
    required String businessId,
    required String currencyCode,
    required double grossTaxableSales,
    required double taxablePurchases,
  }) {
    final j = activeJurisdiction(businessId, currencyCode);
    final rate = j.standardVatPercent / 100.0;
    final outputVat = grossTaxableSales * rate;
    final inputVat = taxablePurchases * rate;
    final netPayable = (outputVat - inputVat) < 0
        ? 0.0
        : (outputVat - inputVat);
    return TaxScheduleSummary(
      currencyCode: currencyCode.trim().isEmpty
          ? 'USD'
          : currencyCode.trim().toUpperCase(),
      jurisdiction: j,
      grossTaxableSales: grossTaxableSales,
      taxablePurchases: taxablePurchases,
      outputVat: outputVat,
      inputVatCredit: inputVat,
      netVatPayable: netPayable,
    );
  }

  static List<SettlementReconciliationEntry> reconciliationsForBusiness(
    String businessId,
  ) {
    return List.unmodifiable(_reconciliationsByBiz[businessId] ?? const []);
  }

  static SettlementReconciliationEntry recordReconciliation({
    required String businessId,
    required String actorName,
    required String channel,
    required String reference,
    required double ledgerExpected,
    required double statementSettled,
  }) {
    final entry = SettlementReconciliationEntry(
      id: 'rec_${DateTime.now().microsecondsSinceEpoch}',
      channel: channel,
      reference: reference,
      ledgerExpected: ledgerExpected,
      statementSettled: statementSettled,
      reconciledAt: DateTime.now(),
    );
    _reconciliationsByBiz.putIfAbsent(businessId, () => []).insert(0, entry);
    AuditLogService.record(
      businessId: businessId,
      actorName: actorName,
      actorRole: 'FINANCE',
      action: entry.isMatched
          ? 'SETTLEMENT_RECONCILED'
          : 'SETTLEMENT_VARIANCE_FLAGGED',
      details:
          '$channel ($reference): Expected ${ledgerExpected.toStringAsFixed(0)}, Settled ${statementSettled.toStringAsFixed(0)}',
    );
    return entry;
  }
}
