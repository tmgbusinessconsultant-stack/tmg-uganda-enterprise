class ExecutiveSummaryBuilder {
  static String buildExecutiveSnapshot({
    required String slug,
    required String brief,
    required String ownerRole,
    required String currencyCode,
  }) {
    final cleanBrief = brief.trim().replaceAll(RegExp(r'\s+'), ' ');
    final summaryFocus = cleanBrief.length > 140
        ? '${cleanBrief.substring(0, 137)}...'
        : cleanBrief;

    final meta = _metadataForSlug(slug, currencyCode);
    return '''

EXECUTIVE SNAPSHOT

Purpose: $summaryFocus
Risk Profile: ${meta.risk}
Expected ROI / Value: ${meta.roi}
Timeline: ${meta.timeline}
Priority: ${meta.priority}
Owner: $ownerRole
--------------------------------------------------------------------------------''';
  }

  static ({String risk, String roi, String timeline, String priority})
  _metadataForSlug(String slug, String currencyCode) {
    switch (slug) {
      case 'business-plan':
        return (
          risk: 'Medium (Market Execution & Working Capital Assumptions)',
          roi: 'Bank-Grade & Investor-Ready Capital Allocation ($currencyCode)',
          timeline: '36-Month Phased Execution Horizon',
          priority: 'High — Strategic Growth',
        );
      case 'proposal-packs':
        return (
          risk: 'Low-Medium (Scope & Acceptance Governance Controlled)',
          roi:
              'Structured Milestone Delivery & Commercial Margin ($currencyCode)',
          timeline: '4-Phase Delivery Roadmap',
          priority: 'High — Commercial Conversion',
        );
      case 'business-contracts':
        return (
          risk: 'Controlled (Subject to Legal Counsel Review Before Execution)',
          roi:
              'Enforceable Commercial Protection & Liability Caps ($currencyCode)',
          timeline: 'Immediate Upon Counterparty Execution',
          priority: 'Critical — Legal & Commercial',
        );
      case 'sop-builder':
        return (
          risk: 'Low (Standardized ISO-Style Controls & Escalation)',
          roi: 'Reduced Operational Leakage & Audit Readiness',
          timeline: 'Immediate Shift Deployment',
          priority: 'High — Operational Excellence',
        );
      case 'company-policies':
      case 'policy-risk-suite':
        return (
          risk: 'Controlled (Mandatory Compliance & Audit Trail)',
          roi: 'Enterprise Governance & Regulatory Alignment',
          timeline: 'Annual Review Cycle',
          priority: 'High — Corporate Governance',
        );
      case 'risk-management':
        return (
          risk: 'Active Enterprise Risk Mitigation',
          roi: 'Protected Margins, Cash Controls & Business Continuity',
          timeline: 'Quarterly Audit & Control Review',
          priority: 'Critical — Enterprise Risk',
        );
      default:
        return (
          risk: 'Low-Medium (Structured Executive Execution)',
          roi: 'Measurable Productivity & Decision Quality ($currencyCode)',
          timeline: '14 / 30 / 90-Day Execution Window',
          priority: 'High — Executive Deliverable',
        );
    }
  }
}
